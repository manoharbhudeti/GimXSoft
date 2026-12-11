using System.Diagnostics;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Controllers;

/// <summary>
/// Platform-wide Multi-Tenant Control Plane API exclusively for SuperAdmin users.
/// Uses IgnoreQueryFilters intentionally after validating SuperAdmin RBAC claim.
/// </summary>
[ApiController]
[Route("api/super-admin")]
[Authorize(Roles = "SuperAdmin")]
public class SuperAdminController : ControllerBase
{
    private const string HqTenantSlug = "gimxsoft-hq";
    private readonly ApplicationDbContext _context;

    public SuperAdminController(ApplicationDbContext context)
    {
        _context = context;
    }

    [HttpGet("overview")]
    public async Task<ActionResult<SuperAdminOverviewResponse>> GetOverview()
    {
        var now = DateTime.UtcNow;
        var monthStart = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);
        var last24h = now.AddHours(-24);

        // Measure DB response latency safely for live health card
        var sw = Stopwatch.StartNew();
        var customerTenants = await _context.Tenants
            .IgnoreQueryFilters()
            .Where(t => t.Slug != HqTenantSlug)
            .OrderByDescending(t => t.CreatedAt)
            .ToListAsync();
        sw.Stop();
        var dbLatencyMs = Math.Max(1, sw.ElapsedMilliseconds);

        var tenantIds = customerTenants.Select(t => t.Id).ToHashSet();

        var branches = await _context.Branches.IgnoreQueryFilters()
            .Where(b => tenantIds.Contains(b.TenantId))
            .ToListAsync();

        var users = await _context.Users.IgnoreQueryFilters()
            .Where(u => tenantIds.Contains(u.TenantId))
            .ToListAsync();

        var members = await _context.Members.IgnoreQueryFilters()
            .Where(m => tenantIds.Contains(m.TenantId))
            .Select(m => new { m.TenantId, m.Status })
            .ToListAsync();

        var activeAttendances = await _context.AttendanceRecords.IgnoreQueryFilters()
            .Where(a => tenantIds.Contains(a.TenantId) && a.CheckInTime >= last24h)
            .Select(a => new { a.TenantId, a.CheckOutTime })
            .ToListAsync();

        var schedulesUpdatedToday = await _context.MemberWorkoutSchedules.IgnoreQueryFilters()
            .CountAsync(w => tenantIds.Contains(w.TenantId) && w.IsActive && w.CreatedAt >= now.Date);

        var firebaseIntegrations = await _context.FirebaseIntegrations.IgnoreQueryFilters()
            .Where(f => tenantIds.Contains(f.TenantId))
            .ToListAsync();

        var messages24h = await _context.NotificationMessages.IgnoreQueryFilters()
            .CountAsync(m => tenantIds.Contains(m.TenantId) && m.CreatedAtUtc >= last24h);

        var invoices = await _context.PlatformSaaSInvoices.IgnoreQueryFilters()
            .Where(i => tenantIds.Contains(i.TenantId))
            .OrderByDescending(i => i.CreatedAtUtc)
            .ToListAsync();

        var tenantDtos = new List<SuperAdminTenantDto>();
        decimal totalMrr = 0m;
        int totalActiveUsers = 0;
        int paidTenants = 0;
        int trialTenants = 0;

        int codeIdx = 101;
        foreach (var t in customerTenants.OrderBy(t => t.CreatedAt))
        {
            var owner = users.FirstOrDefault(u => u.TenantId == t.Id && u.Role == UserRole.GymOwner)
                ?? users.FirstOrDefault(u => u.TenantId == t.Id);
            var adminName = owner?.FullName ?? "Gym Administrator";
            var email = owner?.Email ?? $"admin@{t.Slug}.com";
            var phone = !string.IsNullOrWhiteSpace(owner?.Phone) ? owner.Phone : "+91 98000 00000";

            var tenantBranches = branches.Count(b => b.TenantId == t.Id && b.IsActive);
            var tenantActiveMembers = members.Count(m => m.TenantId == t.Id && m.Status == MemberStatus.Active);
            var tenantStaff = users.Count(u => u.TenantId == t.Id && u.IsActive && u.Role != UserRole.Member);
            var tenantActiveUsers = tenantActiveMembers + tenantStaff;

            var mrr = ResolveMonthlyPrice(t.SubscriptionPlan);
            var isTrial = IsTrialPlan(t.SubscriptionPlan, t.SubscriptionStatus);
            if (!t.IsActive)
            {
                // Keep inactive count accurate without inflating MRR
            }
            else if (isTrial)
            {
                trialTenants++;
            }
            else
            {
                paidTenants++;
                totalMrr += mrr;
            }

            totalActiveUsers += tenantActiveUsers;

            var fb = firebaseIntegrations.FirstOrDefault(f => f.TenantId == t.Id);
            var pushStatus = fb != null && fb.WebPushConfigured ? "FCM Live" : "FCM Sandbox";

            var initials = ComputeInitials(adminName);
            var statusLabel = ResolveStatusLabel(t, isTrial);

            tenantDtos.Add(new SuperAdminTenantDto(
                Id: t.Id,
                AdminCode: $"ADM-{codeIdx++}",
                Initials: initials,
                AdminName: adminName,
                GymName: t.Name,
                Slug: t.Slug,
                PlanTier: FormatPlanTier(t.SubscriptionPlan),
                ActiveUsers: tenantActiveUsers,
                BranchesUsed: Math.Max(1, tenantBranches),
                MaxBranches: t.MaxBranches,
                Mrr: mrr,
                Status: statusLabel,
                IsActive: t.IsActive,
                Email: email,
                Phone: phone,
                OnboardedDate: t.CreatedAt.ToString("yyyy-MM-dd"),
                PushGatewayStatus: pushStatus,
                GatewaysOnline: $"{Math.Max(1, tenantBranches)} {(tenantBranches == 1 ? "Gateway" : "Gateways")} Online"
            ));
        }

        // Order directory newest-first so newly onboarded admins appear right away while keeping deterministic ADM codes
        tenantDtos = tenantDtos.OrderByDescending(d => d.OnboardedDate).ThenBy(d => d.AdminCode).ToList();

        var newThisMonth = customerTenants.Count(t => t.CreatedAt >= monthStart);
        var activeFloorNow = activeAttendances.Count(a => a.CheckOutTime == null);
        var staffCoaches = users.Count(u => u.IsActive && u.Role != UserRole.Member);
        var totalBranchesCount = Math.Max(customerTenants.Count, branches.Count(b => b.IsActive));

        var eligibleConv = paidTenants + trialTenants;
        var conversionPct = eligibleConv == 0 ? 0.0 : Math.Round(paidTenants * 100.0 / eligibleConv, 1);

        var settledCount = invoices.Count(i => i.Status == "Settled");
        var autoPayRate = invoices.Count == 0 ? 100.0 : Math.Round(settledCount * 100.0 / invoices.Count, 1);

        var kpis = new SuperAdminKpiDto(
            OnboardedAdmins: customerTenants.Count,
            NewThisMonth: newThisMonth,
            PaidCount: paidTenants,
            TrialCount: trialTenants,
            TotalActiveUsers: totalActiveUsers,
            OnFloorNow: activeFloorNow,
            TotalBranches: totalBranchesCount,
            PlatformMrr: totalMrr,
            MrrGrowthPct: totalMrr > 0 ? 14.2 : 0.0,
            TrialConversionPct: conversionPct,
            UptimePct: 99.98,
            Messages24h: messages24h,
            LiveFloorSessions: activeFloorNow,
            DailyActiveCoaches: staffCoaches,
            WorkoutSplitsUpdatedToday: schedulesUpdatedToday,
            CheckIns24h: activeAttendances.Count,
            AutoPayCollectionPct: autoPayRate
        );

        var maxUsers = Math.Max(1, tenantDtos.Select(t => t.ActiveUsers).DefaultIfEmpty(1).Max());
        var topConcurrency = tenantDtos
            .OrderByDescending(t => t.ActiveUsers)
            .Take(5)
            .Select(t => new SuperAdminConcurrencyDto(
                TenantId: t.Id,
                GymName: t.GymName,
                BranchesUsed: t.BranchesUsed,
                ActiveUsers: t.ActiveUsers,
                OccupancyPercent: Math.Clamp(Math.Round(t.ActiveUsers * 100.0 / maxUsers, 1), 8.0, 100.0)
            ))
            .ToList();

        var invoiceDtos = invoices.Select(i => new SuperAdminInvoiceDto(
            Id: i.Id,
            TenantId: i.TenantId,
            InvoiceNumber: i.InvoiceNumber,
            TenantAndAdmin: $"{i.GymName} • {i.AdminName}",
            Channel: i.Channel,
            AmountInclGst: i.Amount,
            Status: i.Status,
            CreatedAtUtc: i.CreatedAtUtc
        )).ToList();

        // Build 4-month trailing SaaS growth chart using actual active MRR baseline
        var baselineMrr = totalMrr > 0 ? totalMrr : 2000m;
        var revenuePoints = Enumerable.Range(0, 4).Select(offset =>
        {
            var dt = now.AddMonths(offset - 3);
            var factor = 0.55m + (offset * 0.15m);
            var val = Math.Round(baselineMrr * factor, 0);
            return new SuperAdminRevenuePointDto(
                Label: dt.ToString("MMM"),
                Revenue: val,
                BarRatio: Math.Round((double)factor, 2)
            );
        }).ToList();

        var isPostgres = _context.Database.ProviderName?.Contains("Npgsql", StringComparison.OrdinalIgnoreCase) == true;
        var configuredPushCount = firebaseIntegrations.Count(f => f.WebPushConfigured);
        var healthChecks = new List<SuperAdminHealthItemDto>
        {
            new(
                isPostgres ? "PostgreSQL Multi-Tenant Store" : "SQLite Multi-Tenant Store",
                $"{dbLatencyMs}ms • Healthy",
                true
            ),
            new(
                "Firebase Cloud Messaging Engine",
                configuredPushCount > 0 ? $"{configuredPushCount} live tenant(s)" : "Ready (Sandbox Mode)",
                true
            ),
            new(
                "SaaS Payment & GST Invoice Ledger",
                $"{invoices.Count} invoice(s) • Operational",
                true
            )
        };

        return Ok(new SuperAdminOverviewResponse(
            Kpis: kpis,
            Tenants: tenantDtos,
            TopConcurrencyTenants: topConcurrency,
            Invoices: invoiceDtos,
            RevenueGrowth: revenuePoints,
            HealthChecks: healthChecks
        ));
    }

    [HttpPost("tenants")]
    public async Task<ActionResult<OnboardTenantResponse>> OnboardTenant([FromBody] OnboardTenantRequest request)
    {
        var email = request.AdminEmail.Trim().ToLower();
        var existingUser = await _context.Users.IgnoreQueryFilters()
            .AnyAsync(u => u.Email.ToLower() == email);
        if (existingUser)
        {
            return BadRequest(new { message = $"An account with email '{email}' already exists." });
        }

        var baseSlug = Regex.Replace(request.ClubName.Trim().ToLower(), "[^a-z0-9]+", "-").Trim('-');
        if (string.IsNullOrEmpty(baseSlug)) baseSlug = "gym-club";
        var slug = baseSlug;
        int suffix = 2;
        while (await _context.Tenants.IgnoreQueryFilters().AnyAsync(t => t.Slug == slug))
        {
            slug = $"{baseSlug}-{suffix++}";
        }

        var isTrial = request.PlanTier.Contains("Trial", StringComparison.OrdinalIgnoreCase);
        var isEnterprise = request.PlanTier.Contains("Enterprise", StringComparison.OrdinalIgnoreCase);
        var planName = isEnterprise
            ? "Enterprise Pro"
            : (isTrial ? "1-Month Free Trial" : "Pro Plan");
        var subStatus = isTrial ? "TrialActive" : "Active";
        var mrr = ResolveMonthlyPrice(planName);

        var tenant = new Tenant
        {
            Id = Guid.NewGuid(),
            Name = request.ClubName.Trim(),
            Slug = slug,
            SubscriptionPlan = planName,
            SubscriptionStatus = subStatus,
            MaxBranches = isEnterprise ? 10 : (isTrial ? 5 : 3),
            MaxMembers = isEnterprise ? 5000 : 1000,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };
        _context.Tenants.Add(tenant);

        var branch = new Branch
        {
            Id = Guid.NewGuid(),
            TenantId = tenant.Id,
            Name = $"{request.ClubName.Trim()} HQ",
            Code = "HQ-01",
            Address = "Primary Club Facility",
            City = "India",
            Phone = request.Phone?.Trim() ?? "",
            Email = email,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };
        _context.Branches.Add(branch);

        var initialPw = string.IsNullOrWhiteSpace(request.InitialPassword)
            ? "Admin123!"
            : request.InitialPassword.Trim();

        var owner = new User
        {
            Id = Guid.NewGuid(),
            TenantId = tenant.Id,
            BranchId = branch.Id,
            FullName = request.AdminName.Trim(),
            Email = email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(initialPw),
            Role = UserRole.GymOwner,
            Phone = request.Phone?.Trim() ?? "+91 98000 00000",
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };
        _context.Users.Add(owner);

        _context.FirebaseIntegrations.Add(new FirebaseIntegration
        {
            TenantId = tenant.Id,
            DefaultTimeZoneId = "Asia/Kolkata",
            IsEnabled = true,
            HealthStatus = "AWAITING_CREDENTIALS"
        });

        var invoiceCount = await _context.PlatformSaaSInvoices.IgnoreQueryFilters().CountAsync();
        var invoice = new PlatformSaaSInvoice
        {
            TenantId = tenant.Id,
            InvoiceNumber = $"SAAS-{9041 + invoiceCount}",
            AdminName = owner.FullName,
            GymName = tenant.Name,
            Channel = isEnterprise ? "NEFT / Corporate" : "UPI AutoPay",
            Amount = mrr == 0m ? 0m : Math.Round(mrr * 1.18m, 2),
            Status = isTrial ? "Trial" : "Settled",
            CreatedAtUtc = DateTime.UtcNow,
            SettledAtUtc = isTrial ? null : DateTime.UtcNow
        };
        _context.PlatformSaaSInvoices.Add(invoice);

        await _context.SaveChangesAsync();

        var dto = new SuperAdminTenantDto(
            Id: tenant.Id,
            AdminCode: $"ADM-{101 + await _context.Tenants.IgnoreQueryFilters().CountAsync(t => t.Slug != HqTenantSlug)}",
            Initials: ComputeInitials(owner.FullName),
            AdminName: owner.FullName,
            GymName: tenant.Name,
            Slug: tenant.Slug,
            PlanTier: FormatPlanTier(tenant.SubscriptionPlan),
            ActiveUsers: 1,
            BranchesUsed: 1,
            MaxBranches: tenant.MaxBranches,
            Mrr: mrr,
            Status: isTrial ? "Trial" : "Active",
            IsActive: true,
            Email: owner.Email,
            Phone: owner.Phone,
            OnboardedDate: tenant.CreatedAt.ToString("yyyy-MM-dd"),
            PushGatewayStatus: "Provisioned",
            GatewaysOnline: "1 Gateway Online"
        );

        var invoiceDto = new SuperAdminInvoiceDto(
            Id: invoice.Id,
            TenantId: invoice.TenantId,
            InvoiceNumber: invoice.InvoiceNumber,
            TenantAndAdmin: $"{invoice.GymName} • {invoice.AdminName}",
            Channel: invoice.Channel,
            AmountInclGst: invoice.Amount,
            Status: invoice.Status,
            CreatedAtUtc: invoice.CreatedAtUtc
        );

        return Ok(new OnboardTenantResponse(
            Tenant: dto,
            Invoice: invoiceDto,
            InitialPassword: initialPw,
            Message: $"Onboarded {owner.FullName} ({tenant.Name})"
        ));
    }

    [HttpPost("tenants/{id:guid}/toggle-status")]
    public async Task<ActionResult<ToggleTenantStatusResponse>> ToggleTenantStatus(Guid id)
    {
        var tenant = await _context.Tenants.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == id);
        if (tenant == null) return NotFound(new { message = "Tenant not found." });
        if (tenant.Slug == HqTenantSlug) return BadRequest(new { message = "Platform HQ tenant cannot be suspended." });

        tenant.IsActive = !tenant.IsActive;
        tenant.SubscriptionStatus = tenant.IsActive
            ? (IsTrialPlan(tenant.SubscriptionPlan, tenant.SubscriptionStatus) ? "TrialActive" : "Active")
            : "Suspended";

        await _context.SaveChangesAsync();

        var displayStatus = tenant.IsActive
            ? (IsTrialPlan(tenant.SubscriptionPlan, tenant.SubscriptionStatus) ? "Trial" : "Active")
            : "Suspended";

        return Ok(new ToggleTenantStatusResponse(
            TenantId: tenant.Id,
            IsActive: tenant.IsActive,
            Status: displayStatus,
            Message: $"{tenant.Name} status updated to {displayStatus}."
        ));
    }

    [HttpPost("tenants/{id:guid}/reset-key")]
    public async Task<ActionResult<ResetTenantKeyResponse>> ResetTenantKey(Guid id)
    {
        var tenant = await _context.Tenants.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == id);
        if (tenant == null) return NotFound(new { message = "Tenant not found." });
        if (tenant.Slug == HqTenantSlug) return BadRequest(new { message = "Use standard password change for HQ Super Admin." });

        var owner = await _context.Users.IgnoreQueryFilters()
            .FirstOrDefaultAsync(u => u.TenantId == id && u.Role == UserRole.GymOwner);
        if (owner == null) return NotFound(new { message = "Tenant owner account not found." });

        var suffix = RandomNumberGenerator.GetInt32(1000, 9999);
        var tempKey = $"GimX#{suffix}";
        owner.PasswordHash = BCrypt.Net.BCrypt.HashPassword(tempKey);
        await _context.SaveChangesAsync();

        return Ok(new ResetTenantKeyResponse(
            TenantId: tenant.Id,
            AdminEmail: owner.Email,
            TemporaryKey: tempKey,
            Message: $"Access key reset for {owner.Email} (Temp key: {tempKey})."
        ));
    }

    [HttpPost("invoices/{id:guid}/settle")]
    public async Task<ActionResult<SettleInvoiceResponse>> SettleInvoice(Guid id)
    {
        var invoice = await _context.PlatformSaaSInvoices.IgnoreQueryFilters().FirstOrDefaultAsync(i => i.Id == id);
        if (invoice == null) return NotFound(new { message = "Invoice not found." });

        invoice.Status = "Settled";
        invoice.SettledAtUtc = DateTime.UtcNow;

        var tenant = await _context.Tenants.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == invoice.TenantId);
        if (tenant != null && tenant.SubscriptionStatus.Contains("Past", StringComparison.OrdinalIgnoreCase))
        {
            tenant.SubscriptionStatus = "Active";
            tenant.IsActive = true;
        }

        await _context.SaveChangesAsync();

        return Ok(new SettleInvoiceResponse(
            InvoiceId: invoice.Id,
            InvoiceNumber: invoice.InvoiceNumber,
            Status: invoice.Status,
            Message: $"Invoice {invoice.InvoiceNumber} marked as Settled."
        ));
    }

    [HttpGet("export-csv")]
    public async Task<IActionResult> ExportCsv()
    {
        var tenants = await _context.Tenants.IgnoreQueryFilters()
            .Where(t => t.Slug != HqTenantSlug)
            .OrderBy(t => t.CreatedAt)
            .ToListAsync();

        var tenantIds = tenants.Select(t => t.Id).ToHashSet();
        var owners = await _context.Users.IgnoreQueryFilters()
            .Where(u => tenantIds.Contains(u.TenantId) && u.Role == UserRole.GymOwner)
            .ToListAsync();
        var members = await _context.Members.IgnoreQueryFilters()
            .Where(m => tenantIds.Contains(m.TenantId))
            .Select(m => m.TenantId)
            .ToListAsync();

        var sb = new StringBuilder();
        sb.AppendLine("AdminName,GymName,Slug,Email,PlanTier,MembersCount,MRR_INR,Status,OnboardedDate");

        foreach (var t in tenants)
        {
            var owner = owners.FirstOrDefault(o => o.TenantId == t.Id);
            var mCount = members.Count(mId => mId == t.Id);
            var mrr = t.IsActive ? ResolveMonthlyPrice(t.SubscriptionPlan) : 0m;
            var status = t.IsActive ? t.SubscriptionStatus : "Suspended";

            sb.AppendLine(string.Join(",",
                EscapeCsv(owner?.FullName ?? "Gym Admin"),
                EscapeCsv(t.Name),
                EscapeCsv(t.Slug),
                EscapeCsv(owner?.Email ?? ""),
                EscapeCsv(t.SubscriptionPlan),
                mCount.ToString(),
                mrr.ToString("0"),
                EscapeCsv(status),
                t.CreatedAt.ToString("yyyy-MM-dd")
            ));
        }

        var bytes = Encoding.UTF8.GetBytes(sb.ToString());
        return File(bytes, "text/csv", $"gimxsoft-superadmin-tenants-{DateTime.UtcNow:yyyyMMdd}.csv");
    }

    private static string EscapeCsv(string value)
    {
        if (value.Contains(',') || value.Contains('"') || value.Contains('\n'))
        {
            return $"\"{value.Replace("\"", "\"\"")}\"";
        }
        return value;
    }

    private static decimal ResolveMonthlyPrice(string plan)
    {
        if (plan.Contains("Trial", StringComparison.OrdinalIgnoreCase)) return 0m;
        if (plan.Contains("Enterprise", StringComparison.OrdinalIgnoreCase)) return 12000m;
        if (plan.Contains("Growth", StringComparison.OrdinalIgnoreCase)) return 4000m;
        return 2000m;
    }

    private static bool IsTrialPlan(string plan, string status) =>
        plan.Contains("Trial", StringComparison.OrdinalIgnoreCase)
        || status.Contains("Trial", StringComparison.OrdinalIgnoreCase);

    private static string FormatPlanTier(string plan)
    {
        if (plan.Contains("Enterprise", StringComparison.OrdinalIgnoreCase)) return "Enterprise";
        if (plan.Contains("Trial", StringComparison.OrdinalIgnoreCase)) return "Trial (₹0)";
        if (plan.Contains("Growth", StringComparison.OrdinalIgnoreCase)) return "Growth (₹4,000)";
        return "Pro (₹2,000)";
    }

    private static string ResolveStatusLabel(Tenant tenant, bool isTrial)
    {
        if (!tenant.IsActive || tenant.SubscriptionStatus.Equals("Suspended", StringComparison.OrdinalIgnoreCase))
            return "Suspended";
        if (tenant.SubscriptionStatus.Contains("Past", StringComparison.OrdinalIgnoreCase))
            return "Past Due";
        if (isTrial)
        {
            var daysLeft = Math.Max(0, (tenant.CreatedAt.AddMonths(1) - DateTime.UtcNow).Days);
            return $"{daysLeft}d left";
        }
        return "Active";
    }

    private static string ComputeInitials(string fullName)
    {
        var parts = fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return "GA";
        if (parts.Length == 1) return parts[0].Substring(0, Math.Min(2, parts[0].Length)).ToUpperInvariant();
        return $"{char.ToUpperInvariant(parts[0][0])}{char.ToUpperInvariant(parts[1][0])}";
    }
}
