using System.ComponentModel.DataAnnotations;

namespace GimXSoft.Api.DTOs;

public record SuperAdminKpiDto(
    int OnboardedAdmins,
    int NewThisMonth,
    int PaidCount,
    int TrialCount,
    int TotalActiveUsers,
    int OnFloorNow,
    int TotalBranches,
    decimal PlatformMrr,
    double MrrGrowthPct,
    double TrialConversionPct,
    double UptimePct,
    int Messages24h,
    int LiveFloorSessions,
    int DailyActiveCoaches,
    int WorkoutSplitsUpdatedToday,
    int CheckIns24h,
    double AutoPayCollectionPct
);

public record SuperAdminTenantDto(
    Guid Id,
    string AdminCode,
    string Initials,
    string AdminName,
    string GymName,
    string Slug,
    string PlanTier,
    int ActiveUsers,
    int BranchesUsed,
    int MaxBranches,
    decimal Mrr,
    string Status,
    bool IsActive,
    string Email,
    string Phone,
    string OnboardedDate,
    string PushGatewayStatus,
    string GatewaysOnline
);

public record SuperAdminConcurrencyDto(
    Guid TenantId,
    string GymName,
    int BranchesUsed,
    int ActiveUsers,
    double OccupancyPercent
);

public record SuperAdminInvoiceDto(
    Guid Id,
    Guid TenantId,
    string InvoiceNumber,
    string TenantAndAdmin,
    string Channel,
    decimal AmountInclGst,
    string Status,
    DateTime CreatedAtUtc
);

public record SuperAdminRevenuePointDto(
    string Label,
    decimal Revenue,
    double BarRatio
);

public record SuperAdminHealthItemDto(
    string ServiceName,
    string MetricText,
    bool IsHealthy
);

public record SuperAdminOverviewResponse(
    SuperAdminKpiDto Kpis,
    List<SuperAdminTenantDto> Tenants,
    List<SuperAdminConcurrencyDto> TopConcurrencyTenants,
    List<SuperAdminInvoiceDto> Invoices,
    List<SuperAdminRevenuePointDto> RevenueGrowth,
    List<SuperAdminHealthItemDto> HealthChecks
);

public record OnboardTenantRequest(
    [Required] string AdminName,
    [Required] string ClubName,
    [Required, EmailAddress] string AdminEmail,
    string? Phone = null,
    string PlanTier = "Trial (₹0)",
    string? InitialPassword = null
);

public record OnboardTenantResponse(
    SuperAdminTenantDto Tenant,
    SuperAdminInvoiceDto? Invoice,
    string InitialPassword,
    string Message
);

public record ToggleTenantStatusResponse(
    Guid TenantId,
    bool IsActive,
    string Status,
    string Message
);

public record ResetTenantKeyResponse(
    Guid TenantId,
    string AdminEmail,
    string TemporaryKey,
    string Message
);

public record SettleInvoiceResponse(
    Guid InvoiceId,
    string InvoiceNumber,
    string Status,
    string Message
);
