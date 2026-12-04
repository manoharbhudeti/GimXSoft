using GimXSoft.Api.Data;
using GimXSoft.Api.Entities;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Services;

/// <summary>
/// Tenant-isolated background automation &amp; scheduling engine for Firebase Cloud Messaging.
/// Executes queued/retry dispatches, scheduled broadcast campaigns, daily 06:00 AM workouts,
/// 30-min session reminders, membership expiry (7d/3d/0d), 5-day inactivity alerts, and Sunday fitness summaries.
/// </summary>
public class NotificationSchedulerBackgroundService : BackgroundService
{
    private readonly IServiceProvider _serviceProvider;
    private readonly ILogger<NotificationSchedulerBackgroundService> _logger;
    private readonly TimeSpan _pollInterval = TimeSpan.FromSeconds(20);

    public NotificationSchedulerBackgroundService(
        IServiceProvider serviceProvider,
        ILogger<NotificationSchedulerBackgroundService> logger)
    {
        _serviceProvider = serviceProvider;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        _logger.LogInformation("Notification Scheduler Background Service started.");
        await Task.Delay(TimeSpan.FromSeconds(5), stoppingToken);

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await RunSingleCycleAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unhandled exception inside Notification Scheduler background cycle.");
            }

            try
            {
                await Task.Delay(_pollInterval, stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }

        _logger.LogInformation("Notification Scheduler Background Service shutting down gracefully.");
    }

    public async Task RunSingleCycleAsync(CancellationToken ct = default)
    {
        using var scope = _serviceProvider.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var dispatch = scope.ServiceProvider.GetRequiredService<INotificationDispatchService>();

        await ProcessDueMessagesAndRetriesAsync(context, dispatch, ct);
        await ProcessScheduledCampaignsAsync(context, dispatch, ct);
        await ProcessTenantAutomationRulesAsync(context, dispatch, ct);
    }

    private static async Task ProcessDueMessagesAndRetriesAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var dueIds = await context.NotificationMessages
            .IgnoreQueryFilters()
            .Where(m =>
                (m.Status == NotificationDeliveryStatus.Queued && (!m.ScheduledForUtc.HasValue || m.ScheduledForUtc <= now)) ||
                (m.Status == NotificationDeliveryStatus.RetryScheduled && m.NextRetryAtUtc.HasValue && m.NextRetryAtUtc <= now))
            .OrderBy(m => m.CreatedAtUtc)
            .Take(50)
            .Select(m => new { m.TenantId, m.Id })
            .ToListAsync(ct);

        foreach (var item in dueIds)
        {
            await dispatch.ProcessExistingQueuedMessageAsync(item.TenantId, item.Id, ct);
        }
    }

    private static async Task ProcessScheduledCampaignsAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var dueCampaigns = await context.NotificationCampaigns
            .IgnoreQueryFilters()
            .Where(c => c.Status == NotificationCampaignStatus.Scheduled && c.ScheduledAtUtc.HasValue && c.ScheduledAtUtc <= now)
            .OrderBy(c => c.ScheduledAtUtc)
            .Take(10)
            .Select(c => new { c.TenantId, c.Id })
            .ToListAsync(ct);

        foreach (var c in dueCampaigns)
        {
            await dispatch.ExecuteCampaignAsync(c.TenantId, c.Id, retryEligibleOnly: false, ct);
        }
    }

    private async Task ProcessTenantAutomationRulesAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        CancellationToken ct)
    {
        var activeTenants = await context.Tenants
            .IgnoreQueryFilters()
            .Where(t => t.IsActive)
            .Select(t => new { t.Id, t.Name })
            .ToListAsync(ct);

        var nowUtc = DateTime.UtcNow;

        foreach (var tenant in activeTenants)
        {
            var integration = await context.FirebaseIntegrations
                .IgnoreQueryFilters()
                .FirstOrDefaultAsync(f => f.TenantId == tenant.Id, ct);

            if (integration != null && !integration.IsEnabled)
            {
                continue;
            }

            var tenantRules = await context.NotificationAutomationRules
                .IgnoreQueryFilters()
                .Where(r => r.TenantId == tenant.Id && r.IsEnabled)
                .ToListAsync(ct);

            foreach (var rule in tenantRules)
            {
                var tz = ResolveTimeZone(rule.TimeZoneId ?? integration?.DefaultTimeZoneId ?? "Asia/Kolkata");
                var localNow = TimeZoneInfo.ConvertTimeFromUtc(nowUtc, tz);

                try
                {
                    switch (rule.WorkflowType)
                    {
                        case NotificationAutomationWorkflow.DailyWorkoutReminder:
                            await EvaluateDailyWorkoutRuleAsync(context, dispatch, tenant.Id, rule, localNow, ct);
                            break;

                        case NotificationAutomationWorkflow.WorkoutSessionReminder:
                            await EvaluateWorkoutSessionReminderRuleAsync(context, dispatch, tenant.Id, rule, localNow, ct);
                            break;

                        case NotificationAutomationWorkflow.MembershipExpiry:
                            await EvaluateMembershipExpiryRuleAsync(context, dispatch, tenant.Id, rule, localNow, nowUtc, ct);
                            break;

                        case NotificationAutomationWorkflow.InactivityAlert:
                            await EvaluateInactivityRuleAsync(context, dispatch, tenant.Id, rule, localNow, nowUtc, ct);
                            break;

                        case NotificationAutomationWorkflow.WeeklyFitnessSummary:
                            await EvaluateWeeklySummaryRuleAsync(context, dispatch, tenant.Id, rule, localNow, nowUtc, ct);
                            break;
                    }
                }
                catch (Exception ex)
                {
                    _logger.LogWarning(ex, "Automation rule {RuleId} failed for tenant {TenantId}", rule.Id, tenant.Id);
                }
            }
        }
    }

    private static async Task EvaluateDailyWorkoutRuleAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        Guid tenantId,
        NotificationAutomationRule rule,
        DateTime localNow,
        CancellationToken ct)
    {
        var (targetHour, targetMinute) = ParseHourMinute(rule.ScheduleExpression, defaultHour: 6, defaultMinute: 0);
        if (localNow.Hour < targetHour || (localNow.Hour == targetHour && localNow.Minute < targetMinute))
        {
            return;
        }

        var schedulesQuery = context.MemberWorkoutSchedules
            .IgnoreQueryFilters()
            .Include(s => s.Member)
            .Include(s => s.WorkoutTemplate)
            .Where(s => s.TenantId == tenantId && s.IsActive && s.Member != null && s.Member.Status == MemberStatus.Active);

        if (rule.BranchId.HasValue)
        {
            schedulesQuery = schedulesQuery.Where(s => s.Member!.BranchId == rule.BranchId.Value);
        }

        var schedules = await schedulesQuery.ToListAsync(ct);
        var todayKey = localNow.ToString("yyyy-MM-dd");

        foreach (var sch in schedules)
        {
            var member = sch.Member!;
            var idempKey = $"Rule:{rule.Id}:Member:{member.Id}:Date:{todayKey}:DailyWorkout";
            var already = await context.NotificationMessages
                .IgnoreQueryFilters()
                .AnyAsync(m => m.TenantId == tenantId && m.IdempotencyKey == idempKey, ct);
            if (already) continue;

            var vars = new Dictionary<string, string>
            {
                ["WorkoutName"] = sch.WorkoutTemplate?.Title ?? sch.RoutineTitle ?? "Today's Assigned Split"
            };
            await dispatch.TriggerWorkflowAsync(
                tenantId,
                NotificationAutomationWorkflow.DailyWorkoutReminder,
                member,
                vars,
                $"/member/workouts/{sch.Id}",
                idempKey,
                ct
            );
        }
    }

    private static async Task EvaluateWorkoutSessionReminderRuleAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        Guid tenantId,
        NotificationAutomationRule rule,
        DateTime localNow,
        CancellationToken ct)
    {
        var leadMinutes = rule.MinutesBeforeSession ?? 30;
        var currentMinutes = localNow.Hour * 60 + localNow.Minute;
        var windowEndMinutes = currentMinutes + leadMinutes;

        var schedules = await context.MemberWorkoutSchedules
            .IgnoreQueryFilters()
            .Include(s => s.Member)
            .Include(s => s.WorkoutTemplate)
            .Where(s => s.TenantId == tenantId && s.IsActive && s.Member != null && s.Member.Status == MemberStatus.Active)
            .ToListAsync(ct);

        var todayKey = localNow.ToString("yyyy-MM-dd");

        foreach (var sch in schedules)
        {
            if (rule.BranchId.HasValue && sch.Member!.BranchId != rule.BranchId.Value) continue;

            var (sessHour, sessMin) = ParseHourMinute(sch.ScheduledDeliveryTime, defaultHour: 7, defaultMinute: 0);
            var sessMinutes = sessHour * 60 + sessMin;
            if (sessMinutes < currentMinutes || sessMinutes > windowEndMinutes) continue;

            var idempKey = $"Rule:{rule.Id}:Member:{sch.MemberId}:Date:{todayKey}:Session";
            var already = await context.NotificationMessages
                .IgnoreQueryFilters()
                .AnyAsync(m => m.TenantId == tenantId && m.IdempotencyKey == idempKey, ct);
            if (already) continue;

            await dispatch.TriggerWorkflowAsync(
                tenantId,
                NotificationAutomationWorkflow.WorkoutSessionReminder,
                sch.Member!,
                new Dictionary<string, string> { ["WorkoutName"] = sch.WorkoutTemplate?.Title ?? sch.RoutineTitle ?? "Training Session" },
                $"/member/workouts/{sch.Id}",
                idempKey,
                ct
            );
        }
    }

    private static async Task EvaluateMembershipExpiryRuleAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        Guid tenantId,
        NotificationAutomationRule rule,
        DateTime localNow,
        DateTime nowUtc,
        CancellationToken ct)
    {
        var targetDays = rule.TriggerDaysBefore.HasValue
            ? new[] { rule.TriggerDaysBefore.Value }
            : new[] { 7, 3, 0 };

        var activeSubs = await context.MemberSubscriptions
            .IgnoreQueryFilters()
            .Include(s => s.Member)
            .Include(s => s.MembershipPlan)
            .Where(s => s.TenantId == tenantId && s.Status == SubscriptionStatus.Active && s.Member != null && s.EndDate >= nowUtc.Date)
            .ToListAsync(ct);

        var todayKey = localNow.ToString("yyyy-MM-dd");

        foreach (var sub in activeSubs)
        {
            if (rule.BranchId.HasValue && sub.Member!.BranchId != rule.BranchId.Value) continue;

            var daysLeft = (int)Math.Ceiling((sub.EndDate.Date - nowUtc.Date).TotalDays);
            if (!targetDays.Contains(daysLeft)) continue;

            var idempKey = $"Rule:{rule.Id}:Member:{sub.MemberId}:Date:{todayKey}:Expiry:{daysLeft}d";
            var already = await context.NotificationMessages
                .IgnoreQueryFilters()
                .AnyAsync(m => m.TenantId == tenantId && m.IdempotencyKey == idempKey, ct);
            if (already) continue;

            var vars = new Dictionary<string, string>
            {
                ["MembershipPlan"] = sub.MembershipPlan?.Name ?? "Club Membership",
                ["ExpiryDate"] = sub.EndDate.ToString("dd MMM yyyy"),
                ["DaysRemaining"] = Math.Max(0, daysLeft).ToString()
            };

            await dispatch.TriggerWorkflowAsync(
                tenantId,
                NotificationAutomationWorkflow.MembershipExpiry,
                sub.Member!,
                vars,
                "/member/membership",
                idempKey,
                ct
            );
        }
    }

    private static async Task EvaluateInactivityRuleAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        Guid tenantId,
        NotificationAutomationRule rule,
        DateTime localNow,
        DateTime nowUtc,
        CancellationToken ct)
    {
        var thresholdDays = rule.InactivityThresholdDays ?? 5;
        var cutoff = nowUtc.AddDays(-thresholdDays);

        var membersQuery = context.Members
            .IgnoreQueryFilters()
            .Where(m => m.TenantId == tenantId && m.Status == MemberStatus.Active && m.JoiningDate <= cutoff);

        if (rule.BranchId.HasValue)
        {
            membersQuery = membersQuery.Where(m => m.BranchId == rule.BranchId.Value);
        }

        var members = await membersQuery.ToListAsync(ct);
        var recentAttendanceMemberIds = (await context.AttendanceRecords
            .IgnoreQueryFilters()
            .Where(a => a.TenantId == tenantId && a.CheckInTime >= cutoff)
            .Select(a => a.MemberId)
            .Distinct()
            .ToListAsync(ct)).ToHashSet();

        var todayKey = localNow.ToString("yyyy-MM-dd");

        foreach (var member in members)
        {
            if (recentAttendanceMemberIds.Contains(member.Id)) continue;

            // Throttle inactivity reminders to at most once every 5 days per member
            var recentReminder = await context.NotificationMessages
                .IgnoreQueryFilters()
                .AnyAsync(m => m.TenantId == tenantId &&
                               m.MemberId == member.Id &&
                               m.Category == NotificationTemplateCategory.InactivityReminder &&
                               m.CreatedAtUtc >= nowUtc.AddDays(-thresholdDays), ct);
            if (recentReminder) continue;

            var idempKey = $"Rule:{rule.Id}:Member:{member.Id}:Date:{todayKey}:Inactive";
            await dispatch.TriggerWorkflowAsync(
                tenantId,
                NotificationAutomationWorkflow.InactivityAlert,
                member,
                null,
                "/member/workouts",
                idempKey,
                ct
            );
        }
    }

    private static async Task EvaluateWeeklySummaryRuleAsync(
        ApplicationDbContext context,
        INotificationDispatchService dispatch,
        Guid tenantId,
        NotificationAutomationRule rule,
        DateTime localNow,
        DateTime nowUtc,
        CancellationToken ct)
    {
        if (localNow.DayOfWeek != DayOfWeek.Sunday) return;
        var (targetHour, targetMinute) = ParseHourMinute(rule.ScheduleExpression, defaultHour: 19, defaultMinute: 0);
        if (localNow.Hour < targetHour || (localNow.Hour == targetHour && localNow.Minute < targetMinute)) return;

        var membersQuery = context.Members
            .IgnoreQueryFilters()
            .Where(m => m.TenantId == tenantId && m.Status == MemberStatus.Active);
        if (rule.BranchId.HasValue)
        {
            membersQuery = membersQuery.Where(m => m.BranchId == rule.BranchId.Value);
        }

        var members = await membersQuery.ToListAsync(ct);
        var todayKey = localNow.ToString("yyyy-MM-dd");
        var weekAgo = nowUtc.AddDays(-7);

        foreach (var member in members)
        {
            var idempKey = $"Rule:{rule.Id}:Member:{member.Id}:Date:{todayKey}:Weekly";
            var already = await context.NotificationMessages
                .IgnoreQueryFilters()
                .AnyAsync(m => m.TenantId == tenantId && m.IdempotencyKey == idempKey, ct);
            if (already) continue;

            var checkIns = await context.AttendanceRecords
                .IgnoreQueryFilters()
                .CountAsync(a => a.TenantId == tenantId && a.MemberId == member.Id && a.CheckInTime >= weekAgo, ct);

            var workoutsCompleted = await context.WorkoutCompletions
                .IgnoreQueryFilters()
                .CountAsync(w => w.TenantId == tenantId && w.MemberId == member.Id && w.CompletedAt >= weekAgo, ct);

            await dispatch.TriggerWorkflowAsync(
                tenantId,
                NotificationAutomationWorkflow.WeeklyFitnessSummary,
                member,
                new Dictionary<string, string>
                {
                    ["WorkoutName"] = $"{workoutsCompleted} workout(s), {checkIns} check-in(s) this week"
                },
                "/member/progress",
                idempKey,
                ct
            );
        }
    }

    private static TimeZoneInfo ResolveTimeZone(string? id)
    {
        if (!string.IsNullOrWhiteSpace(id))
        {
            try { return TimeZoneInfo.FindSystemTimeZoneById(id); } catch { }
            if (id.Equals("Asia/Kolkata", StringComparison.OrdinalIgnoreCase))
            {
                try { return TimeZoneInfo.FindSystemTimeZoneById("India Standard Time"); } catch { }
            }
        }
        return TimeZoneInfo.Utc;
    }

    private static (int hour, int minute) ParseHourMinute(string? expr, int defaultHour, int defaultMinute)
    {
        if (string.IsNullOrWhiteSpace(expr)) return (defaultHour, defaultMinute);
        var parts = expr.Split(':');
        if (parts.Length >= 2 &&
            int.TryParse(parts[^2].Trim(), out var h) &&
            int.TryParse(parts[^1].Trim(), out var m) &&
            h is >= 0 and <= 23 &&
            m is >= 0 and <= 59)
        {
            return (h, m);
        }
        return (defaultHour, defaultMinute);
    }
}
