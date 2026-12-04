using System.Text.Json;
using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using GimXSoft.Api.Hubs;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Services;

public interface INotificationDispatchService
{
    Task<Dictionary<string, string>> BuildMemberVariablesAsync(
        Guid tenantId,
        Member member,
        Dictionary<string, string>? overrides = null,
        CancellationToken ct = default);

    Task<NotificationSendBatchResponse> SendToMemberAsync(
        Guid tenantId,
        Guid memberId,
        NotificationTemplateCategory category,
        string title,
        string body,
        string? imageUrl = null,
        string? deepLink = null,
        Guid? templateId = null,
        string? templateCode = null,
        Dictionary<string, string>? variables = null,
        string? idempotencyKey = null,
        Guid? triggeredByRuleId = null,
        Guid? createdByUserId = null,
        bool isTest = false,
        Guid? targetDeviceId = null,
        DateTime? scheduledForUtc = null,
        CancellationToken ct = default);

    Task TriggerWorkflowAsync(
        Guid tenantId,
        NotificationAutomationWorkflow workflow,
        Member member,
        Dictionary<string, string>? variables = null,
        string? defaultDeepLink = null,
        string? idempotencyKey = null,
        CancellationToken ct = default);

    Task<NotificationAudiencePreviewDto> PreviewAudienceAsync(
        Guid tenantId,
        NotificationAudienceSegment segment,
        Guid? branchId = null,
        Guid? specificPlanId = null,
        List<Guid>? customMemberIds = null,
        CancellationToken ct = default);

    Task ExecuteCampaignAsync(
        Guid tenantId,
        Guid campaignId,
        bool retryEligibleOnly = false,
        CancellationToken ct = default);

    Task ProcessExistingQueuedMessageAsync(
        Guid tenantId,
        Guid notificationMessageId,
        CancellationToken ct = default);
}

public class NotificationDispatchService : INotificationDispatchService
{
    private const int MaxRetryAttempts = 3;
    private static readonly int[] RetryBackoffMinutes = [2, 10, 30];

    private readonly ApplicationDbContext _context;
    private readonly IFcmSender _fcmSender;
    private readonly IHubContext<NotificationHub, INotificationHubClient>? _hubContext;
    private readonly ILogger<NotificationDispatchService> _logger;

    public NotificationDispatchService(
        ApplicationDbContext context,
        IFcmSender fcmSender,
        ILogger<NotificationDispatchService> logger,
        IHubContext<NotificationHub, INotificationHubClient>? hubContext = null)
    {
        _context = context;
        _fcmSender = fcmSender;
        _logger = logger;
        _hubContext = hubContext;
    }

    public async Task<Dictionary<string, string>> BuildMemberVariablesAsync(
        Guid tenantId,
        Member member,
        Dictionary<string, string>? overrides = null,
        CancellationToken ct = default)
    {
        var tenantName = await _context.Tenants
            .IgnoreQueryFilters()
            .Where(t => t.Id == tenantId)
            .Select(t => t.Name)
            .FirstOrDefaultAsync(ct) ?? "GimXSoft Club";

        var activeSub = await _context.MemberSubscriptions
            .IgnoreQueryFilters()
            .Include(s => s.MembershipPlan)
            .Where(s => s.TenantId == tenantId && s.MemberId == member.Id && s.Status == SubscriptionStatus.Active)
            .OrderByDescending(s => s.EndDate)
            .FirstOrDefaultAsync(ct);

        var latestSchedule = await _context.MemberWorkoutSchedules
            .IgnoreQueryFilters()
            .Include(w => w.WorkoutTemplate)
            .Where(w => w.TenantId == tenantId && w.MemberId == member.Id && w.IsActive)
            .OrderByDescending(w => w.UpdatedAt)
            .FirstOrDefaultAsync(ct);

        string? trainerName = null;
        if (member.AssignedTrainerId.HasValue)
        {
            trainerName = await _context.Users
                .IgnoreQueryFilters()
                .Where(u => u.TenantId == tenantId && u.Id == member.AssignedTrainerId.Value)
                .Select(u => u.FullName)
                .FirstOrDefaultAsync(ct);
        }

        var daysRemaining = activeSub != null
            ? Math.Max(0, (int)Math.Ceiling((activeSub.EndDate.Date - DateTime.UtcNow.Date).TotalDays))
            : 0;

        var vars = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["MemberName"] = $"{member.FirstName} {member.LastName}".Trim(),
            ["GymName"] = tenantName,
            ["WorkoutName"] = latestSchedule?.WorkoutTemplate?.Title ?? latestSchedule?.RoutineTitle ?? "Daily Training Split",
            ["TrainerName"] = trainerName ?? "Head Coach",
            ["MembershipPlan"] = activeSub?.MembershipPlan?.Name ?? "Club Membership",
            ["ExpiryDate"] = activeSub != null ? activeSub.EndDate.ToString("dd MMM yyyy") : "Active",
            ["Amount"] = activeSub != null ? $"₹{activeSub.PricePaid:N0}" : "₹0",
            ["DaysRemaining"] = daysRemaining.ToString()
        };

        if (overrides != null)
        {
            foreach (var kv in overrides)
            {
                if (!string.IsNullOrWhiteSpace(kv.Value))
                {
                    vars[kv.Key] = kv.Value;
                }
            }
        }

        return vars;
    }

    public async Task<NotificationSendBatchResponse> SendToMemberAsync(
        Guid tenantId,
        Guid memberId,
        NotificationTemplateCategory category,
        string title,
        string body,
        string? imageUrl = null,
        string? deepLink = null,
        Guid? templateId = null,
        string? templateCode = null,
        Dictionary<string, string>? variables = null,
        string? idempotencyKey = null,
        Guid? triggeredByRuleId = null,
        Guid? createdByUserId = null,
        bool isTest = false,
        Guid? targetDeviceId = null,
        DateTime? scheduledForUtc = null,
        CancellationToken ct = default)
    {
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var existing = await _context.NotificationMessages
                .IgnoreQueryFilters()
                .Where(m => m.TenantId == tenantId && m.IdempotencyKey == idempotencyKey)
                .ToListAsync(ct);

            if (existing.Count > 0)
            {
                var existingMemberName = await GetMemberNameAsync(tenantId, memberId, ct);
                return BuildBatchResponse(
                    existing,
                    existingMemberName,
                    new Dictionary<Guid, string>(),
                    "Duplicate idempotency key detected — returning previously recorded dispatch."
                );
            }
        }

        var member = await _context.Members
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == memberId, ct);

        if (member == null)
        {
            return new NotificationSendBatchResponse(false, 0, 0, 0, 0, "Failed", "Member not found in tenant.", new());
        }

        var memberName = $"{member.FirstName} {member.LastName}".Trim();
        var mergedVars = await BuildMemberVariablesAsync(tenantId, member, variables, ct);
        var renderedTitle = NotificationTemplateRenderer.RenderText(title, mergedVars);
        var renderedBody = NotificationTemplateRenderer.RenderText(body, mergedVars);
        var safeDeepLink = NotificationTemplateRenderer.SanitizeDeepLink(deepLink);

        if (!isTest)
        {
            var blockReason = await CheckComplianceBlockReasonAsync(tenantId, memberId, category, ct);
            if (blockReason != null)
            {
                var cancelledRecord = new NotificationMessage
                {
                    TenantId = tenantId,
                    BranchId = member.BranchId,
                    MemberId = memberId,
                    TemplateId = templateId,
                    TemplateCode = templateCode,
                    Category = category,
                    Title = renderedTitle,
                    Body = renderedBody,
                    ImageUrl = imageUrl,
                    DeepLink = safeDeepLink,
                    Status = NotificationDeliveryStatus.Cancelled,
                    FailureReason = blockReason,
                    ErrorCode = "OPTED_OUT_OR_SUPPRESSED",
                    IdempotencyKey = idempotencyKey,
                    TriggeredByRuleId = triggeredByRuleId,
                    CreatedByUserId = createdByUserId,
                    CreatedAtUtc = DateTime.UtcNow
                };
                _context.NotificationMessages.Add(cancelledRecord);
                await _context.SaveChangesAsync(ct);
                return BuildBatchResponse(new[] { cancelledRecord }, memberName, new Dictionary<Guid, string>(), blockReason);
            }
        }

        // Scheduled future delivery
        if (scheduledForUtc.HasValue && scheduledForUtc.Value > DateTime.UtcNow.AddSeconds(15))
        {
            var queued = new NotificationMessage
            {
                TenantId = tenantId,
                BranchId = member.BranchId,
                MemberId = memberId,
                MemberDeviceId = targetDeviceId,
                TemplateId = templateId,
                TemplateCode = templateCode,
                Category = category,
                Title = renderedTitle,
                Body = renderedBody,
                ImageUrl = imageUrl,
                DeepLink = safeDeepLink,
                DataPayloadJson = JsonSerializer.Serialize(new { category = category.ToString(), deepLink = safeDeepLink ?? "/member/notifications" }),
                Status = NotificationDeliveryStatus.Queued,
                IdempotencyKey = idempotencyKey,
                TriggeredByRuleId = triggeredByRuleId,
                CreatedByUserId = createdByUserId,
                IsTest = isTest,
                ScheduledForUtc = scheduledForUtc.Value.ToUniversalTime(),
                CreatedAtUtc = DateTime.UtcNow
            };
            _context.NotificationMessages.Add(queued);
            await _context.SaveChangesAsync(ct);
            return BuildBatchResponse(new[] { queued }, memberName, new Dictionary<Guid, string>(), "Notification queued for scheduled delivery.");
        }

        var devicesQuery = _context.MemberDevices
            .IgnoreQueryFilters()
            .Where(d => d.TenantId == tenantId && d.MemberId == memberId && d.IsActive && d.NotificationPermissionGranted);

        if (targetDeviceId.HasValue)
        {
            devicesQuery = devicesQuery.Where(d => d.Id == targetDeviceId.Value);
        }

        var devices = await devicesQuery.ToListAsync(ct);
        if (devices.Count == 0)
        {
            var noDeviceRecord = new NotificationMessage
            {
                TenantId = tenantId,
                BranchId = member.BranchId,
                MemberId = memberId,
                TemplateId = templateId,
                TemplateCode = templateCode,
                Category = category,
                Title = renderedTitle,
                Body = renderedBody,
                ImageUrl = imageUrl,
                DeepLink = safeDeepLink,
                Status = NotificationDeliveryStatus.Failed,
                FailureReason = "Member has no active registered device with push permission enabled.",
                ErrorCode = "NO_ACTIVE_DEVICE",
                IdempotencyKey = idempotencyKey,
                TriggeredByRuleId = triggeredByRuleId,
                CreatedByUserId = createdByUserId,
                IsTest = isTest,
                CreatedAtUtc = DateTime.UtcNow
            };
            _context.NotificationMessages.Add(noDeviceRecord);
            await _context.SaveChangesAsync(ct);
            return BuildBatchResponse(new[] { noDeviceRecord }, memberName, new Dictionary<Guid, string>(), noDeviceRecord.FailureReason);
        }

        var platformMap = devices.ToDictionary(d => d.Id, d => d.Platform.ToString());
        var createdRecords = new List<NotificationMessage>();
        var tokens = devices.Select(d => d.FcmToken).ToList();

        var fcmResults = await _fcmSender.SendMulticastAsync(
            tokens,
            new FcmSendPayload(
                renderedTitle,
                renderedBody,
                imageUrl,
                safeDeepLink ?? "/member/notifications",
                new Dictionary<string, string>
                {
                    ["category"] = category.ToString(),
                    ["memberId"] = memberId.ToString()
                }
            ),
            ct
        );

        var now = DateTime.UtcNow;
        for (var i = 0; i < devices.Count; i++)
        {
            var device = devices[i];
            var result = fcmResults[i];
            var itemKey = !string.IsNullOrWhiteSpace(idempotencyKey)
                ? (devices.Count == 1 ? idempotencyKey : $"{idempotencyKey}:dev:{device.Id}")
                : null;

            var msg = new NotificationMessage
            {
                TenantId = tenantId,
                BranchId = member.BranchId,
                MemberId = memberId,
                MemberDeviceId = device.Id,
                TemplateId = templateId,
                TemplateCode = templateCode,
                Category = category,
                Title = renderedTitle,
                Body = renderedBody,
                ImageUrl = imageUrl,
                DeepLink = safeDeepLink ?? "/member/notifications",
                DataPayloadJson = JsonSerializer.Serialize(new { category = category.ToString(), deepLink = safeDeepLink ?? "/member/notifications" }),
                Status = result.Status,
                FcmMessageId = result.FcmMessageId,
                FailureReason = result.FailureReason,
                ErrorCode = result.ErrorCode,
                RetryCount = 0,
                NextRetryAtUtc = result.Status == NotificationDeliveryStatus.RetryScheduled ? now.AddMinutes(RetryBackoffMinutes[0]) : null,
                IdempotencyKey = itemKey,
                TriggeredByRuleId = triggeredByRuleId,
                CreatedByUserId = createdByUserId,
                IsTest = isTest,
                SentAtUtc = now,
                AcceptedAtUtc = result.Status == NotificationDeliveryStatus.AcceptedByFCM ? now : null,
                CreatedAtUtc = now
            };

            _context.NotificationMessages.Add(msg);

            _context.NotificationDeliveryAttempts.Add(new NotificationDeliveryAttempt
            {
                TenantId = tenantId,
                NotificationMessageId = msg.Id,
                MemberId = memberId,
                MemberDeviceId = device.Id,
                AttemptNumber = 1,
                Status = result.Status,
                FcmMessageId = result.FcmMessageId,
                FcmErrorCode = result.ErrorCode,
                FailureReason = result.FailureReason,
                HttpStatusCode = result.HttpStatusCode,
                AttemptedAtUtc = now
            });

            if (result.Status == NotificationDeliveryStatus.InvalidToken)
            {
                DeactivateInvalidDevice(device, result.ErrorCode, result.FailureReason, now);
            }
            else if (result.Status == NotificationDeliveryStatus.AcceptedByFCM)
            {
                device.LastSeenAt = now;
                device.UpdatedAt = now;
            }

            createdRecords.Add(msg);
        }

        await _context.SaveChangesAsync(ct);
        await BroadcastNotificationsAsync(tenantId, memberId, createdRecords, memberName, platformMap);

        return BuildBatchResponse(createdRecords, memberName, platformMap, null);
    }

    public async Task TriggerWorkflowAsync(
        Guid tenantId,
        NotificationAutomationWorkflow workflow,
        Member member,
        Dictionary<string, string>? variables = null,
        string? defaultDeepLink = null,
        string? idempotencyKey = null,
        CancellationToken ct = default)
    {
        var rule = await _context.NotificationAutomationRules
            .IgnoreQueryFilters()
            .Include(r => r.Template)
            .Where(r => r.TenantId == tenantId && r.WorkflowType == workflow && (r.BranchId == null || r.BranchId == member.BranchId))
            .OrderByDescending(r => r.BranchId != null)
            .FirstOrDefaultAsync(ct);

        if (rule == null || !rule.IsEnabled)
        {
            return;
        }

        NotificationTemplate? template = rule.Template;
        if (template == null && !string.IsNullOrWhiteSpace(rule.TemplateCode))
        {
            template = await _context.NotificationTemplates
                .IgnoreQueryFilters()
                .FirstOrDefaultAsync(t => t.TenantId == tenantId && t.TemplateCode == rule.TemplateCode && t.IsActive, ct);
        }

        var (fallbackCategory, fallbackTitle, fallbackBody, fallbackDeepLink) = GetWorkflowDefaults(workflow);
        var category = template?.Category ?? fallbackCategory;
        var title = template?.NotificationTitle ?? fallbackTitle;
        var body = template?.NotificationBody ?? fallbackBody;
        var deepLink = defaultDeepLink ?? template?.DeepLink ?? fallbackDeepLink;

        var result = await SendToMemberAsync(
            tenantId: tenantId,
            memberId: member.Id,
            category: category,
            title: title,
            body: body,
            imageUrl: template?.ImageUrl,
            deepLink: deepLink,
            templateId: template?.Id,
            templateCode: template?.TemplateCode ?? rule.TemplateCode,
            variables: variables,
            idempotencyKey: idempotencyKey,
            triggeredByRuleId: rule.Id,
            ct: ct
        );

        rule.LastExecutedAtUtc = DateTime.UtcNow;
        rule.TotalExecutions += 1;
        rule.AcceptedDispatches += result.AcceptedByFcmCount;
        rule.FailedDispatches += result.FailedCount + result.InvalidTokenCount;
        await _context.SaveChangesAsync(ct);
    }

    public async Task<NotificationAudiencePreviewDto> PreviewAudienceAsync(
        Guid tenantId,
        NotificationAudienceSegment segment,
        Guid? branchId = null,
        Guid? specificPlanId = null,
        List<Guid>? customMemberIds = null,
        CancellationToken ct = default)
    {
        var members = await ResolveSegmentMembersAsync(tenantId, segment, branchId, specificPlanId, customMemberIds, ct);
        var memberIds = members.Select(m => m.Id).ToList();

        var suppressedSet = (await _context.NotificationSuppressions
            .IgnoreQueryFilters()
            .Where(s => s.TenantId == tenantId && memberIds.Contains(s.MemberId) && s.IsActive)
            .Select(s => s.MemberId)
            .ToListAsync(ct)).ToHashSet();

        var consentMap = await _context.NotificationConsents
            .IgnoreQueryFilters()
            .Where(c => c.TenantId == tenantId && memberIds.Contains(c.MemberId))
            .ToDictionaryAsync(c => c.MemberId, c => c.HasConsented, ct);

        var prefMap = await _context.NotificationPreferences
            .IgnoreQueryFilters()
            .Where(p => p.TenantId == tenantId && memberIds.Contains(p.MemberId))
            .ToDictionaryAsync(p => p.MemberId, p => p.PushEnabled && p.PromotionalCampaignsEnabled, ct);

        var deviceCountMap = await _context.MemberDevices
            .IgnoreQueryFilters()
            .Where(d => d.TenantId == tenantId && memberIds.Contains(d.MemberId) && d.IsActive && d.NotificationPermissionGranted)
            .GroupBy(d => d.MemberId)
            .ToDictionaryAsync(g => g.Key, g => g.Count(), ct);

        int eligibleDevices = 0;
        int excludedCount = 0;
        var samples = new List<NotificationAudienceMemberPreviewDto>();

        foreach (var m in members)
        {
            var hasConsent = !consentMap.TryGetValue(m.Id, out var cVal) || cVal;
            var pushOk = (!prefMap.TryGetValue(m.Id, out var pVal) || pVal) && !suppressedSet.Contains(m.Id);
            var devCount = deviceCountMap.TryGetValue(m.Id, out var dc) ? dc : 0;

            if (!hasConsent || !pushOk || devCount == 0)
            {
                excludedCount++;
            }
            else
            {
                eligibleDevices += devCount;
            }

            if (samples.Count < 15)
            {
                samples.Add(new NotificationAudienceMemberPreviewDto(
                    m.Id,
                    $"{m.FirstName} {m.LastName}".Trim(),
                    m.Email,
                    devCount,
                    hasConsent,
                    pushOk
                ));
            }
        }

        return new NotificationAudiencePreviewDto(
            segment.ToString(),
            members.Count,
            eligibleDevices,
            excludedCount,
            samples
        );
    }

    public async Task ExecuteCampaignAsync(
        Guid tenantId,
        Guid campaignId,
        bool retryEligibleOnly = false,
        CancellationToken ct = default)
    {
        var campaign = await _context.NotificationCampaigns
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(c => c.TenantId == tenantId && c.Id == campaignId, ct);

        if (campaign == null) return;
        if (campaign.Status is NotificationCampaignStatus.Paused or NotificationCampaignStatus.Cancelled) return;

        var now = DateTime.UtcNow;
        campaign.Status = NotificationCampaignStatus.Processing;
        campaign.StartedAtUtc ??= now;
        campaign.UpdatedAtUtc = now;

        List<NotificationCampaignRecipient> pendingRecipients;
        if (!retryEligibleOnly)
        {
            List<Guid>? customIds = null;
            if (!string.IsNullOrWhiteSpace(campaign.CustomMemberIdsJson))
            {
                try { customIds = JsonSerializer.Deserialize<List<Guid>>(campaign.CustomMemberIdsJson); } catch { }
            }

            var members = await ResolveSegmentMembersAsync(
                tenantId,
                campaign.AudienceSegment,
                campaign.BranchId,
                campaign.SpecificPlanId,
                customIds,
                ct
            );

            campaign.TotalRecipients = members.Count;
            var memberIds = members.Select(m => m.Id).ToList();

            var devicesByMember = (await _context.MemberDevices
                .IgnoreQueryFilters()
                .Where(d => d.TenantId == tenantId && memberIds.Contains(d.MemberId) && d.IsActive && d.NotificationPermissionGranted)
                .ToListAsync(ct))
                .GroupBy(d => d.MemberId)
                .ToDictionary(g => g.Key, g => g.ToList());

            int suppressed = 0;
            var existingRecipientKeys = (await _context.NotificationCampaignRecipients
                .IgnoreQueryFilters()
                .Where(r => r.TenantId == tenantId && r.CampaignId == campaignId)
                .Select(r => new { r.MemberId, r.MemberDeviceId })
                .ToListAsync(ct))
                .Select(x => $"{x.MemberId}:{x.MemberDeviceId}")
                .ToHashSet();

            pendingRecipients = new List<NotificationCampaignRecipient>();
            foreach (var member in members)
            {
                var blockReason = await CheckComplianceBlockReasonAsync(tenantId, member.Id, NotificationTemplateCategory.CustomNotification, ct, isCampaign: true);
                if (blockReason != null)
                {
                    suppressed++;
                    if (!existingRecipientKeys.Contains($"{member.Id}:"))
                    {
                        _context.NotificationCampaignRecipients.Add(new NotificationCampaignRecipient
                        {
                            TenantId = tenantId,
                            CampaignId = campaignId,
                            MemberId = member.Id,
                            MemberName = $"{member.FirstName} {member.LastName}".Trim(),
                            Status = NotificationDeliveryStatus.Cancelled,
                            FailureReason = blockReason,
                            ErrorCode = "OPTED_OUT_OR_SUPPRESSED",
                            ProcessedAtUtc = now
                        });
                    }
                    continue;
                }

                if (!devicesByMember.TryGetValue(member.Id, out var devs) || devs.Count == 0)
                {
                    if (!existingRecipientKeys.Contains($"{member.Id}:"))
                    {
                        _context.NotificationCampaignRecipients.Add(new NotificationCampaignRecipient
                        {
                            TenantId = tenantId,
                            CampaignId = campaignId,
                            MemberId = member.Id,
                            MemberName = $"{member.FirstName} {member.LastName}".Trim(),
                            Status = NotificationDeliveryStatus.Failed,
                            FailureReason = "No active registered device with notification permission.",
                            ErrorCode = "NO_ACTIVE_DEVICE",
                            ProcessedAtUtc = now
                        });
                    }
                    continue;
                }

                foreach (var dev in devs)
                {
                    if (existingRecipientKeys.Contains($"{member.Id}:{dev.Id}")) continue;
                    var rec = new NotificationCampaignRecipient
                    {
                        TenantId = tenantId,
                        CampaignId = campaignId,
                        MemberId = member.Id,
                        MemberDeviceId = dev.Id,
                        MemberName = $"{member.FirstName} {member.LastName}".Trim(),
                        Platform = dev.Platform,
                        Status = NotificationDeliveryStatus.Queued
                    };
                    _context.NotificationCampaignRecipients.Add(rec);
                    pendingRecipients.Add(rec);
                }
            }

            campaign.SuppressedCount = suppressed;
            await _context.SaveChangesAsync(ct);
        }
        else
        {
            pendingRecipients = await _context.NotificationCampaignRecipients
                .IgnoreQueryFilters()
                .Where(r => r.TenantId == tenantId && r.CampaignId == campaignId &&
                            (r.Status == NotificationDeliveryStatus.RetryScheduled || r.Status == NotificationDeliveryStatus.Failed) &&
                            r.ErrorCode != "NO_ACTIVE_DEVICE")
                .ToListAsync(ct);
        }

        var deviceIds = pendingRecipients
            .Where(r => r.MemberDeviceId.HasValue)
            .Select(r => r.MemberDeviceId!.Value)
            .Distinct()
            .ToList();

        var deviceLookup = await _context.MemberDevices
            .IgnoreQueryFilters()
            .Where(d => d.TenantId == tenantId && deviceIds.Contains(d.Id))
            .ToDictionaryAsync(d => d.Id, ct);

        var memberLookup = await _context.Members
            .IgnoreQueryFilters()
            .Where(m => m.TenantId == tenantId && pendingRecipients.Select(r => r.MemberId).Distinct().Contains(m.Id))
            .ToDictionaryAsync(m => m.Id, ct);

        var safeDeepLink = NotificationTemplateRenderer.SanitizeDeepLink(campaign.DeepLink) ?? "/member/notifications";
        var hasDynamicVars = NotificationTemplateRenderer.ExtractVariables(campaign.Title, campaign.Body).Count > 0;

        if (!hasDynamicVars && pendingRecipients.Count > 0)
        {
            // Fast 500-token multicast batches when campaign message doesn't customize per-member variables
            foreach (var recBatch in pendingRecipients.Where(r => r.MemberDeviceId.HasValue && deviceLookup.ContainsKey(r.MemberDeviceId.Value)).Chunk(500))
            {
                var tokens = recBatch.Select(r => deviceLookup[r.MemberDeviceId!.Value].FcmToken).ToList();
                var results = await _fcmSender.SendMulticastAsync(
                    tokens,
                    new FcmSendPayload(
                        campaign.Title,
                        campaign.Body,
                        campaign.ImageUrl,
                        safeDeepLink,
                        new Dictionary<string, string> { ["campaignId"] = campaign.Id.ToString() }
                    ),
                    ct
                );

                for (var i = 0; i < recBatch.Length; i++)
                {
                    ApplyRecipientFcmResult(tenantId, campaign, recBatch[i], deviceLookup[recBatch[i].MemberDeviceId!.Value], results[i], campaign.Title, campaign.Body, safeDeepLink, now);
                }
            }
        }
        else
        {
            foreach (var rec in pendingRecipients)
            {
                if (!rec.MemberDeviceId.HasValue || !deviceLookup.TryGetValue(rec.MemberDeviceId.Value, out var device) || !device.IsActive)
                {
                    rec.Status = NotificationDeliveryStatus.Failed;
                    rec.FailureReason = "Target device no longer active.";
                    rec.ErrorCode = "DEVICE_INACTIVE";
                    rec.ProcessedAtUtc = now;
                    continue;
                }

                string title = campaign.Title;
                string body = campaign.Body;
                if (memberLookup.TryGetValue(rec.MemberId, out var mem))
                {
                    var vars = await BuildMemberVariablesAsync(tenantId, mem, null, ct);
                    title = NotificationTemplateRenderer.RenderText(campaign.Title, vars);
                    body = NotificationTemplateRenderer.RenderText(campaign.Body, vars);
                }

                var result = await _fcmSender.SendSingleAsync(
                    device.FcmToken,
                    new FcmSendPayload(
                        title,
                        body,
                        campaign.ImageUrl,
                        safeDeepLink,
                        new Dictionary<string, string> { ["campaignId"] = campaign.Id.ToString(), ["memberId"] = rec.MemberId.ToString() }
                    ),
                    ct
                );

                ApplyRecipientFcmResult(tenantId, campaign, rec, device, result, title, body, safeDeepLink, now);
            }
        }

        await RecalculateCampaignCountersAsync(tenantId, campaign, now, ct);
    }

    public async Task ProcessExistingQueuedMessageAsync(
        Guid tenantId,
        Guid notificationMessageId,
        CancellationToken ct = default)
    {
        var msg = await _context.NotificationMessages
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == notificationMessageId, ct);

        if (msg == null) return;
        if (msg.Status != NotificationDeliveryStatus.Queued && msg.Status != NotificationDeliveryStatus.RetryScheduled)
        {
            return;
        }

        var now = DateTime.UtcNow;
        if (!msg.IsTest)
        {
            var blockReason = await CheckComplianceBlockReasonAsync(tenantId, msg.MemberId, msg.Category, ct);
            if (blockReason != null)
            {
                msg.Status = NotificationDeliveryStatus.Cancelled;
                msg.FailureReason = blockReason;
                msg.ErrorCode = "OPTED_OUT_OR_SUPPRESSED";
                await _context.SaveChangesAsync(ct);
                return;
            }
        }

        var devicesQuery = _context.MemberDevices
            .IgnoreQueryFilters()
            .Where(d => d.TenantId == tenantId && d.MemberId == msg.MemberId && d.IsActive && d.NotificationPermissionGranted);
        if (msg.MemberDeviceId.HasValue)
        {
            devicesQuery = devicesQuery.Where(d => d.Id == msg.MemberDeviceId.Value);
        }

        var device = await devicesQuery.FirstOrDefaultAsync(ct);
        if (device == null)
        {
            msg.Status = NotificationDeliveryStatus.Failed;
            msg.FailureReason = "No active registered device with push permission.";
            msg.ErrorCode = "NO_ACTIVE_DEVICE";
            await _context.SaveChangesAsync(ct);
            return;
        }

        msg.MemberDeviceId = device.Id;
        msg.Status = NotificationDeliveryStatus.Processing;
        await _context.SaveChangesAsync(ct);

        var result = await _fcmSender.SendSingleAsync(
            device.FcmToken,
            new FcmSendPayload(msg.Title, msg.Body, msg.ImageUrl, msg.DeepLink ?? "/member/notifications"),
            ct
        );

        msg.RetryCount += 1;
        msg.SentAtUtc = now;
        msg.FcmMessageId = result.FcmMessageId;
        msg.ErrorCode = result.ErrorCode;
        msg.FailureReason = result.FailureReason;

        if (result.Status == NotificationDeliveryStatus.AcceptedByFCM)
        {
            msg.Status = NotificationDeliveryStatus.AcceptedByFCM;
            msg.AcceptedAtUtc = now;
            msg.NextRetryAtUtc = null;
            device.LastSeenAt = now;
        }
        else if (result.Status == NotificationDeliveryStatus.InvalidToken)
        {
            msg.Status = NotificationDeliveryStatus.InvalidToken;
            msg.NextRetryAtUtc = null;
            DeactivateInvalidDevice(device, result.ErrorCode, result.FailureReason, now);
        }
        else if (result.Status == NotificationDeliveryStatus.RetryScheduled && msg.RetryCount < MaxRetryAttempts)
        {
            msg.Status = NotificationDeliveryStatus.RetryScheduled;
            var backoffIdx = Math.Clamp(msg.RetryCount - 1, 0, RetryBackoffMinutes.Length - 1);
            msg.NextRetryAtUtc = now.AddMinutes(RetryBackoffMinutes[backoffIdx]);
        }
        else
        {
            msg.Status = NotificationDeliveryStatus.Failed;
            msg.NextRetryAtUtc = null;
        }

        _context.NotificationDeliveryAttempts.Add(new NotificationDeliveryAttempt
        {
            TenantId = tenantId,
            NotificationMessageId = msg.Id,
            MemberId = msg.MemberId,
            MemberDeviceId = device.Id,
            AttemptNumber = msg.RetryCount,
            Status = msg.Status,
            FcmMessageId = result.FcmMessageId,
            FcmErrorCode = result.ErrorCode,
            FailureReason = result.FailureReason,
            HttpStatusCode = result.HttpStatusCode,
            AttemptedAtUtc = now
        });

        await _context.SaveChangesAsync(ct);

        if (_hubContext != null)
        {
            await _hubContext.Clients.Group($"Tenant_{tenantId}")
                .NotificationStatusUpdated(msg.Id, msg.Status.ToString(), msg.FcmMessageId);
        }
    }

    private void ApplyRecipientFcmResult(
        Guid tenantId,
        NotificationCampaign campaign,
        NotificationCampaignRecipient rec,
        MemberDevice device,
        FcmTokenSendResult result,
        string renderedTitle,
        string renderedBody,
        string safeDeepLink,
        DateTime now)
    {
        rec.AttemptCount += 1;
        rec.LastAttemptAtUtc = now;
        rec.ProcessedAtUtc = now;
        rec.FcmMessageId = result.FcmMessageId;
        rec.ErrorCode = result.ErrorCode;
        rec.FailureReason = result.FailureReason;

        if (result.Status == NotificationDeliveryStatus.RetryScheduled && rec.AttemptCount < MaxRetryAttempts)
        {
            rec.Status = NotificationDeliveryStatus.RetryScheduled;
            var idx = Math.Clamp(rec.AttemptCount - 1, 0, RetryBackoffMinutes.Length - 1);
            rec.NextRetryAtUtc = now.AddMinutes(RetryBackoffMinutes[idx]);
        }
        else
        {
            rec.Status = result.Status;
            rec.NextRetryAtUtc = null;
        }

        if (result.Status == NotificationDeliveryStatus.InvalidToken)
        {
            DeactivateInvalidDevice(device, result.ErrorCode, result.FailureReason, now);
        }
        else if (result.Status == NotificationDeliveryStatus.AcceptedByFCM)
        {
            device.LastSeenAt = now;
            device.UpdatedAt = now;
        }

        var msgKey = $"Camp:{campaign.Id}:Rec:{rec.Id}:Attempt:{rec.AttemptCount}";
        _context.NotificationMessages.Add(new NotificationMessage
        {
            TenantId = tenantId,
            BranchId = campaign.BranchId ?? device.BranchId,
            MemberId = rec.MemberId,
            MemberDeviceId = device.Id,
            TemplateId = campaign.TemplateId,
            TemplateCode = campaign.TemplateCode,
            Category = NotificationTemplateCategory.CustomNotification,
            Title = renderedTitle,
            Body = renderedBody,
            ImageUrl = campaign.ImageUrl,
            DeepLink = safeDeepLink,
            Status = rec.Status,
            FcmMessageId = result.FcmMessageId,
            FailureReason = result.FailureReason,
            ErrorCode = result.ErrorCode,
            CampaignId = campaign.Id,
            IdempotencyKey = msgKey,
            SentAtUtc = now,
            AcceptedAtUtc = rec.Status == NotificationDeliveryStatus.AcceptedByFCM ? now : null,
            CreatedAtUtc = now
        });

        _context.NotificationDeliveryAttempts.Add(new NotificationDeliveryAttempt
        {
            TenantId = tenantId,
            CampaignRecipientId = rec.Id,
            MemberId = rec.MemberId,
            MemberDeviceId = device.Id,
            AttemptNumber = rec.AttemptCount,
            Status = rec.Status,
            FcmMessageId = result.FcmMessageId,
            FcmErrorCode = result.ErrorCode,
            FailureReason = result.FailureReason,
            HttpStatusCode = result.HttpStatusCode,
            AttemptedAtUtc = now
        });
    }

    private async Task RecalculateCampaignCountersAsync(Guid tenantId, NotificationCampaign campaign, DateTime now, CancellationToken ct)
    {
        var recs = await _context.NotificationCampaignRecipients
            .IgnoreQueryFilters()
            .Where(r => r.TenantId == tenantId && r.CampaignId == campaign.Id)
            .ToListAsync(ct);

        campaign.TargetedDevicesCount = recs.Count(r => r.MemberDeviceId.HasValue);
        campaign.QueuedCount = recs.Count(r => r.Status == NotificationDeliveryStatus.Queued);
        campaign.AcceptedByFcmCount = recs.Count(r => r.Status == NotificationDeliveryStatus.AcceptedByFCM);
        campaign.FailedCount = recs.Count(r => r.Status == NotificationDeliveryStatus.Failed);
        campaign.InvalidTokenCount = recs.Count(r => r.Status == NotificationDeliveryStatus.InvalidToken);
        campaign.RetryScheduledCount = recs.Count(r => r.Status == NotificationDeliveryStatus.RetryScheduled);
        campaign.CompletedAtUtc = now;
        campaign.UpdatedAtUtc = now;

        if (campaign.AcceptedByFcmCount > 0 && (campaign.FailedCount > 0 || campaign.InvalidTokenCount > 0 || campaign.RetryScheduledCount > 0))
        {
            campaign.Status = NotificationCampaignStatus.PartiallyFailed;
        }
        else if (campaign.AcceptedByFcmCount == 0 && (campaign.FailedCount > 0 || campaign.InvalidTokenCount > 0))
        {
            campaign.Status = NotificationCampaignStatus.Failed;
        }
        else
        {
            campaign.Status = NotificationCampaignStatus.Completed;
        }

        await _context.SaveChangesAsync(ct);

        if (_hubContext != null)
        {
            await _hubContext.Clients.Group($"Tenant_{tenantId}")
                .CampaignProgressUpdated(
                    campaign.Id,
                    campaign.AcceptedByFcmCount,
                    campaign.FailedCount,
                    campaign.InvalidTokenCount,
                    campaign.QueuedCount,
                    campaign.Status.ToString()
                );
        }
    }

    private async Task<List<Member>> ResolveSegmentMembersAsync(
        Guid tenantId,
        NotificationAudienceSegment segment,
        Guid? branchId,
        Guid? specificPlanId,
        List<Guid>? customMemberIds,
        CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var baseQuery = _context.Members
            .IgnoreQueryFilters()
            .Where(m => m.TenantId == tenantId);

        if (branchId.HasValue)
        {
            baseQuery = baseQuery.Where(m => m.BranchId == branchId.Value);
        }

        switch (segment)
        {
            case NotificationAudienceSegment.AllActiveMembers:
                return await baseQuery.Where(m => m.Status == MemberStatus.Active).ToListAsync(ct);

            case NotificationAudienceSegment.ExpiringIn7Days:
            {
                var limit = now.AddDays(7);
                var ids = await _context.MemberSubscriptions
                    .IgnoreQueryFilters()
                    .Where(s => s.TenantId == tenantId && s.Status == SubscriptionStatus.Active && s.EndDate >= now && s.EndDate <= limit)
                    .Select(s => s.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => ids.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.ExpiringIn3Days:
            {
                var limit = now.AddDays(3);
                var ids = await _context.MemberSubscriptions
                    .IgnoreQueryFilters()
                    .Where(s => s.TenantId == tenantId && s.Status == SubscriptionStatus.Active && s.EndDate >= now && s.EndDate <= limit)
                    .Select(s => s.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => ids.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.ExpiredMemberships:
            {
                var expiredIds = await _context.MemberSubscriptions
                    .IgnoreQueryFilters()
                    .Where(s => s.TenantId == tenantId && (s.Status == SubscriptionStatus.Expired || s.EndDate < now))
                    .Select(s => s.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => m.Status == MemberStatus.Expired || expiredIds.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.NewMembersLast14Days:
            {
                var since = now.AddDays(-14);
                return await baseQuery.Where(m => m.JoiningDate >= since).ToListAsync(ct);
            }

            case NotificationAudienceSegment.PendingPaymentDues:
            {
                var dueIds = await _context.PaymentTransactions
                    .IgnoreQueryFilters()
                    .Where(p => p.TenantId == tenantId && p.Status == PaymentStatus.Pending)
                    .Select(p => p.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => dueIds.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.WithoutAttendance5Days:
            {
                var cutoff = now.AddDays(-5);
                var recentIds = await _context.AttendanceRecords
                    .IgnoreQueryFilters()
                    .Where(a => a.TenantId == tenantId && a.CheckInTime >= cutoff)
                    .Select(a => a.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => m.Status == MemberStatus.Active && !recentIds.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.WithoutAttendance7Days:
            {
                var cutoff = now.AddDays(-7);
                var recentIds = await _context.AttendanceRecords
                    .IgnoreQueryFilters()
                    .Where(a => a.TenantId == tenantId && a.CheckInTime >= cutoff)
                    .Select(a => a.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => m.Status == MemberStatus.Active && !recentIds.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.WithAssignedWorkouts:
            {
                var assignedIds = await _context.MemberWorkoutSchedules
                    .IgnoreQueryFilters()
                    .Where(w => w.TenantId == tenantId && w.IsActive)
                    .Select(w => w.MemberId)
                    .Distinct()
                    .ToListAsync(ct);
                return await baseQuery.Where(m => assignedIds.Contains(m.Id)).ToListAsync(ct);
            }

            case NotificationAudienceSegment.Custom:
                if (customMemberIds != null && customMemberIds.Count > 0)
                {
                    return await baseQuery.Where(m => customMemberIds.Contains(m.Id)).ToListAsync(ct);
                }
                if (specificPlanId.HasValue)
                {
                    var planMemberIds = await _context.MemberSubscriptions
                        .IgnoreQueryFilters()
                        .Where(s => s.TenantId == tenantId && s.MembershipPlanId == specificPlanId.Value && s.Status == SubscriptionStatus.Active)
                        .Select(s => s.MemberId)
                        .Distinct()
                        .ToListAsync(ct);
                    return await baseQuery.Where(m => planMemberIds.Contains(m.Id)).ToListAsync(ct);
                }
                return await baseQuery.Where(m => m.Status == MemberStatus.Active).ToListAsync(ct);

            default:
                return await baseQuery.Where(m => m.Status == MemberStatus.Active).ToListAsync(ct);
        }
    }

    private async Task<string?> CheckComplianceBlockReasonAsync(
        Guid tenantId,
        Guid memberId,
        NotificationTemplateCategory category,
        CancellationToken ct,
        bool isCampaign = false)
    {
        var isSuppressed = await _context.NotificationSuppressions
            .IgnoreQueryFilters()
            .AnyAsync(s => s.TenantId == tenantId && s.MemberId == memberId && s.IsActive, ct);
        if (isSuppressed)
        {
            return "Member is on active notification suppression list.";
        }

        var consent = await _context.NotificationConsents
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(c => c.TenantId == tenantId && c.MemberId == memberId, ct);
        if (consent != null && !consent.HasConsented)
        {
            return "Member revoked push notification consent.";
        }

        var pref = await _context.NotificationPreferences
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(p => p.TenantId == tenantId && p.MemberId == memberId, ct);
        if (pref == null) return null;

        if (!pref.PushEnabled)
        {
            return "Member disabled push notifications in preferences.";
        }

        if (isCampaign && !pref.PromotionalCampaignsEnabled)
        {
            return "Member disabled promotional campaign notifications.";
        }

        var allowed = category switch
        {
            NotificationTemplateCategory.DailyWorkoutPlan or NotificationTemplateCategory.WorkoutReminder => pref.WorkoutRemindersEnabled,
            NotificationTemplateCategory.MembershipExpiry or NotificationTemplateCategory.MembershipRenewal => pref.MembershipAlertsEnabled,
            NotificationTemplateCategory.PaymentConfirmation => pref.PaymentReceiptsEnabled,
            NotificationTemplateCategory.FitnessProgress => pref.FitnessProgressEnabled,
            NotificationTemplateCategory.TrainerAssignment => pref.TrainerUpdatesEnabled,
            NotificationTemplateCategory.CustomNotification => pref.PromotionalCampaignsEnabled,
            _ => true
        };

        return allowed ? null : $"Member disabled {category} notifications in preferences.";
    }

    private async Task BroadcastNotificationsAsync(
        Guid tenantId,
        Guid memberId,
        List<NotificationMessage> records,
        string memberName,
        Dictionary<Guid, string> platformMap)
    {
        if (_hubContext == null) return;

        foreach (var r in records)
        {
            var dto = ToDto(r, memberName, r.MemberDeviceId.HasValue && platformMap.TryGetValue(r.MemberDeviceId.Value, out var p) ? p : null);
            await _hubContext.Clients.Group($"Tenant_{tenantId}").NotificationDispatched(dto);
            await _hubContext.Clients.Group($"Member_{tenantId}_{memberId}").NotificationDispatched(dto);
        }
    }

    private static void DeactivateInvalidDevice(MemberDevice device, string? errorCode, string? reason, DateTime now)
    {
        device.IsActive = false;
        device.InvalidatedAt = now;
        device.InvalidationReason = string.IsNullOrWhiteSpace(reason) ? errorCode : reason;
        device.UpdatedAt = now;
    }

    private async Task<string> GetMemberNameAsync(Guid tenantId, Guid memberId, CancellationToken ct)
    {
        var m = await _context.Members
            .IgnoreQueryFilters()
            .Where(x => x.TenantId == tenantId && x.Id == memberId)
            .Select(x => new { x.FirstName, x.LastName })
            .FirstOrDefaultAsync(ct);
        return m == null ? "Member" : $"{m.FirstName} {m.LastName}".Trim();
    }

    private static NotificationSendBatchResponse BuildBatchResponse(
        IEnumerable<NotificationMessage> records,
        string memberName,
        Dictionary<Guid, string> platformMap,
        string? note)
    {
        var list = records.Select(r => ToDto(
            r,
            memberName,
            r.MemberDeviceId.HasValue && platformMap.TryGetValue(r.MemberDeviceId.Value, out var p) ? p : null
        )).ToList();

        var accepted = list.Count(x => x.Status == NotificationDeliveryStatus.AcceptedByFCM.ToString());
        var failed = list.Count(x => x.Status == NotificationDeliveryStatus.Failed.ToString());
        var invalid = list.Count(x => x.Status == NotificationDeliveryStatus.InvalidToken.ToString());
        var overallStatus = accepted > 0
            ? (failed > 0 || invalid > 0 ? "PartiallyAccepted" : "AcceptedByFCM")
            : (list.FirstOrDefault()?.Status ?? "Failed");

        return new NotificationSendBatchResponse(
            accepted > 0 || list.Any(x => x.Status == NotificationDeliveryStatus.Queued.ToString()),
            list.Count(x => x.MemberDeviceId.HasValue),
            accepted,
            failed,
            invalid,
            overallStatus,
            note,
            list
        );
    }

    public static NotificationMessageDto ToDto(NotificationMessage r, string memberName, string? platform) => new(
        r.Id,
        r.TenantId,
        r.BranchId,
        r.MemberId,
        memberName,
        r.MemberDeviceId,
        platform,
        r.TemplateCode,
        r.Category.ToString(),
        r.Title,
        r.Body,
        r.ImageUrl,
        r.DeepLink,
        r.Status.ToString(),
        r.FcmMessageId,
        r.FailureReason,
        r.ErrorCode,
        r.RetryCount,
        r.IsTest,
        r.SentAtUtc,
        r.AcceptedAtUtc,
        r.ReadInAppAtUtc,
        r.CreatedAtUtc
    );

    private static (NotificationTemplateCategory category, string title, string body, string deepLink) GetWorkflowDefaults(NotificationAutomationWorkflow workflow) =>
        workflow switch
        {
            NotificationAutomationWorkflow.DailyWorkoutReminder => (
                NotificationTemplateCategory.DailyWorkoutPlan,
                "Your workout is ready, {{MemberName}}",
                "Today's assigned routine at {{GymName}} is {{WorkoutName}}. Open GIMXSOFT to view sets and reps.",
                "/member/workouts"
            ),
            NotificationAutomationWorkflow.WorkoutSessionReminder => (
                NotificationTemplateCategory.WorkoutReminder,
                "Session starting in 30 minutes, {{MemberName}}",
                "Your {{WorkoutName}} session with {{TrainerName}} begins soon at {{GymName}}.",
                "/member/workouts"
            ),
            NotificationAutomationWorkflow.MembershipExpiry => (
                NotificationTemplateCategory.MembershipExpiry,
                "Membership renewal reminder — {{DaysRemaining}} day(s) left",
                "Hi {{MemberName}}, your {{MembershipPlan}} plan at {{GymName}} expires on {{ExpiryDate}}. Tap to review renewal.",
                "/member/membership"
            ),
            NotificationAutomationWorkflow.PaymentConfirmation => (
                NotificationTemplateCategory.PaymentConfirmation,
                "Payment confirmed: {{Amount}}",
                "Thank you {{MemberName}}! Your payment of {{Amount}} at {{GymName}} is recorded.",
                "/member/payments"
            ),
            NotificationAutomationWorkflow.NewMemberWelcome => (
                NotificationTemplateCategory.WelcomeNotification,
                "Welcome to {{GymName}}, {{MemberName}}!",
                "Your member profile ({{MembershipPlan}}) is active. Enable push alerts to receive daily workouts and progress milestones.",
                "/member/progress"
            ),
            NotificationAutomationWorkflow.InactivityAlert => (
                NotificationTemplateCategory.InactivityReminder,
                "We miss seeing you at {{GymName}}, {{MemberName}}",
                "It has been a few days since your last check-in. Check today's {{WorkoutName}} plan to stay on streak!",
                "/member/workouts"
            ),
            NotificationAutomationWorkflow.WeeklyFitnessSummary => (
                NotificationTemplateCategory.FitnessProgress,
                "Weekly fitness summary for {{MemberName}}",
                "Review this week's check-ins, workout completions, and body measurement progress at {{GymName}}.",
                "/member/progress"
            ),
            NotificationAutomationWorkflow.TrainerAssignment => (
                NotificationTemplateCategory.TrainerAssignment,
                "Coach assigned: {{TrainerName}}",
                "Hi {{MemberName}}, {{TrainerName}} is now your assigned coach at {{GymName}}.",
                "/member/workouts"
            ),
            _ => (
                NotificationTemplateCategory.CustomNotification,
                "Update from {{GymName}}",
                "Hi {{MemberName}}, open GIMXSOFT for your latest update.",
                "/member/notifications"
            )
        };
}
