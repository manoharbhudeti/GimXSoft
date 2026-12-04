using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using GimXSoft.Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Controllers;

/// <summary>
/// Authenticated self-service portal endpoints for logged-in gym members (Role=Member).
/// MemberId and TenantId are derived exclusively from verified JWT claims — preventing cross-member or cross-tenant deep-link access.
/// </summary>
[ApiController]
[Route("api/member-portal")]
[Authorize]
public class MemberPortalController : ControllerBase
{
    private readonly ApplicationDbContext _context;
    private readonly ICurrentTenantService _tenantService;

    public MemberPortalController(ApplicationDbContext context, ICurrentTenantService tenantService)
    {
        _context = context;
        _tenantService = tenantService;
    }

    private (Guid tenantId, Guid memberId)? ResolveAuthenticatedMemberContext()
    {
        if (!_tenantService.TenantId.HasValue || !_tenantService.MemberId.HasValue)
        {
            return null;
        }
        return (_tenantService.TenantId.Value, _tenantService.MemberId.Value);
    }

    [HttpGet("overview")]
    public async Task<ActionResult<object>> GetOverview()
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var member = await _context.Members
            .Include(m => m.Branch)
            .Include(m => m.AssignedTrainer)
            .FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == memberId);

        if (member == null) return NotFound();

        var activeSub = await _context.MemberSubscriptions
            .Include(s => s.MembershipPlan)
            .Where(s => s.TenantId == tenantId && s.MemberId == memberId)
            .OrderByDescending(s => s.EndDate)
            .FirstOrDefaultAsync();

        var daysRemaining = activeSub != null
            ? Math.Max(0, (int)Math.Ceiling((activeSub.EndDate.Date - DateTime.UtcNow.Date).TotalDays))
            : 0;

        var activeWorkoutsCount = await _context.MemberWorkoutSchedules
            .CountAsync(w => w.TenantId == tenantId && w.MemberId == memberId && w.IsActive);

        var unreadNotificationsCount = await _context.NotificationMessages
            .CountAsync(n => n.TenantId == tenantId && n.MemberId == memberId && n.ReadInAppAtUtc == null);

        var activeDevicesCount = await _context.MemberDevices
            .CountAsync(d => d.TenantId == tenantId && d.MemberId == memberId && d.IsActive && d.NotificationPermissionGranted);

        return Ok(new
        {
            memberId = member.Id,
            memberCode = member.MemberCode,
            fullName = member.FullName,
            email = member.Email,
            branchName = member.Branch?.Name ?? "Main Branch",
            trainerName = member.AssignedTrainer?.FullName,
            status = member.Status.ToString(),
            activePlanName = activeSub?.MembershipPlan?.Name ?? "No Active Plan",
            subscriptionEndDate = activeSub?.EndDate,
            daysRemaining,
            activeWorkoutsCount,
            unreadNotificationsCount,
            activeDevicesCount
        });
    }

    [HttpGet("workouts")]
    public async Task<ActionResult<List<MemberWorkoutScheduleDto>>> GetMyWorkouts()
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var schedules = await _context.MemberWorkoutSchedules
            .Include(s => s.Member)
            .Include(s => s.WorkoutTemplate)
            .Include(s => s.AssignedTrainer)
            .Where(s => s.TenantId == tenantId && s.MemberId == memberId && s.IsActive)
            .OrderBy(s => s.DayOfWeek)
            .Select(s => new MemberWorkoutScheduleDto(
                s.Id,
                s.MemberId,
                s.Member != null ? s.Member.FullName : "Member",
                s.WorkoutTemplateId,
                s.WorkoutTemplate != null ? s.WorkoutTemplate.Title : null,
                s.AssignedTrainerId,
                s.AssignedTrainer != null ? s.AssignedTrainer.FullName : null,
                s.DayOfWeek,
                s.ScheduledDeliveryTime,
                s.RoutineTitle,
                s.ExercisesJson,
                s.IsRestDay,
                s.TrainerApproved,
                s.IsActive,
                s.TrainerNotes,
                s.UpdatedAt
            ))
            .ToListAsync();

        return Ok(schedules);
    }

    [HttpGet("workouts/{id:guid}")]
    public async Task<ActionResult<MemberWorkoutScheduleDto>> GetMyWorkoutDetail(Guid id)
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var schedule = await _context.MemberWorkoutSchedules
            .FirstOrDefaultAsync(s => s.TenantId == tenantId && s.Id == id);

        if (schedule == null) return NotFound();
        if (schedule.MemberId != memberId) return Forbid();

        await _context.Entry(schedule).Reference(s => s.Member).LoadAsync();
        await _context.Entry(schedule).Reference(s => s.WorkoutTemplate).LoadAsync();
        await _context.Entry(schedule).Reference(s => s.AssignedTrainer).LoadAsync();

        return Ok(new MemberWorkoutScheduleDto(
            schedule.Id,
            schedule.MemberId,
            schedule.Member?.FullName ?? "Member",
            schedule.WorkoutTemplateId,
            schedule.WorkoutTemplate?.Title,
            schedule.AssignedTrainerId,
            schedule.AssignedTrainer?.FullName,
            schedule.DayOfWeek,
            schedule.ScheduledDeliveryTime,
            schedule.RoutineTitle,
            schedule.ExercisesJson,
            schedule.IsRestDay,
            schedule.TrainerApproved,
            schedule.IsActive,
            schedule.TrainerNotes,
            schedule.UpdatedAt
        ));
    }

    [HttpGet("membership")]
    public async Task<ActionResult<List<MemberSubscriptionDto>>> GetMyMemberships()
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var subs = await _context.MemberSubscriptions
            .Include(s => s.Member)
            .Include(s => s.MembershipPlan)
            .Where(s => s.TenantId == tenantId && s.MemberId == memberId)
            .OrderByDescending(s => s.EndDate)
            .Select(s => new MemberSubscriptionDto(
                s.Id,
                s.TenantId,
                s.MemberId,
                s.Member != null ? s.Member.FullName : "Member",
                s.MembershipPlanId,
                s.MembershipPlan != null ? s.MembershipPlan.Name : "Plan",
                s.StartDate,
                s.EndDate,
                s.PricePaid,
                s.DiscountAmount,
                s.Status.ToString(),
                s.FreezeStartDate,
                s.FreezeEndDate,
                s.Notes,
                s.CreatedAt
            ))
            .ToListAsync();

        return Ok(subs);
    }

    [HttpGet("payments")]
    public async Task<ActionResult<List<PaymentTransactionDto>>> GetMyPayments()
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var payments = await _context.PaymentTransactions
            .Include(p => p.Branch)
            .Include(p => p.Member)
            .Include(p => p.Subscription)
                .ThenInclude(s => s!.MembershipPlan)
            .Where(p => p.TenantId == tenantId && p.MemberId == memberId)
            .OrderByDescending(p => p.CreatedAt)
            .Select(p => new PaymentTransactionDto(
                p.Id,
                p.TenantId,
                p.BranchId,
                p.Branch != null ? p.Branch.Name : null,
                p.MemberId,
                p.Member != null ? p.Member.FullName : "Member",
                p.Member != null ? p.Member.MemberCode : "-",
                p.SubscriptionId,
                p.Subscription != null && p.Subscription.MembershipPlan != null ? p.Subscription.MembershipPlan.Name : null,
                p.InvoiceNumber,
                p.Amount,
                p.PaymentMethod.ToString(),
                p.Status.ToString(),
                p.TransactionReference,
                p.Notes,
                p.CreatedAt
            ))
            .ToListAsync();

        return Ok(payments);
    }

    [HttpGet("progress")]
    public async Task<ActionResult<object>> GetMyProgress()
    {
        var ctx = ResolveAuthenticatedMemberContext();
        if (ctx == null) return Forbid();
        var (tenantId, memberId) = ctx.Value;

        var measurements = await _context.MemberMeasurements
            .Where(m => m.TenantId == tenantId && m.MemberId == memberId)
            .OrderByDescending(m => m.MeasurementDate)
            .Take(20)
            .Select(m => new
            {
                m.Id,
                m.WeightKg,
                m.HeightCm,
                bmi = m.CalculatedBmi,
                m.BodyFatPercentage,
                m.WeightDifferenceKg,
                m.WeightChangePercent,
                recordedAt = m.MeasurementDate
            })
            .ToListAsync();

        var attendanceCount = await _context.AttendanceRecords
            .CountAsync(a => a.TenantId == tenantId && a.MemberId == memberId);

        var workoutCompletionsCount = await _context.WorkoutCompletions
            .CountAsync(w => w.TenantId == tenantId && w.MemberId == memberId);

        return Ok(new
        {
            attendanceCount,
            workoutCompletionsCount,
            measurements
        });
    }
}
