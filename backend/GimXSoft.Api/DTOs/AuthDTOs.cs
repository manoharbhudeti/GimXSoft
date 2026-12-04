using System.ComponentModel.DataAnnotations;
using GimXSoft.Api.Entities;

namespace GimXSoft.Api.DTOs;

public record LoginRequest(
    [Required, EmailAddress] string Email,
    [Required] string Password
);

public record LoginResponse(
    string AccessToken,
    string RefreshToken,
    DateTime ExpiresAt,
    UserDto User,
    TenantSummaryDto Tenant,
    List<BranchDto> Branches
);

public record RefreshTokenRequest(
    [Required] string AccessToken,
    [Required] string RefreshToken
);

public record RegisterTenantRequest(
    [Required] string GymName,
    [Required] string Slug,
    [Required] string AdminFullName,
    [Required, EmailAddress] string AdminEmail,
    [Required, MinLength(6)] string AdminPassword,
    [Required] string BranchName,
    string? BranchAddress,
    string? BranchCity,
    string? Phone
);

public record ChangePasswordRequest(
    [Required] string CurrentPassword,
    [Required, MinLength(6)] string NewPassword
);

public record UserDto(
    Guid Id,
    Guid TenantId,
    Guid? BranchId,
    string FullName,
    string Email,
    string Role,
    string? Phone,
    string? AvatarUrl,
    bool IsActive,
    Guid? MemberId = null
);

public record ActivateMemberPortalRequest(
    [Required] string TenantSlug,
    [Required, EmailAddress] string Email,
    [Required, MinLength(6)] string Password,
    string? MemberCode = null
);

public record TenantSummaryDto(
    Guid Id,
    string Name,
    string Slug,
    string? LogoUrl,
    string SubscriptionPlan,
    string SubscriptionStatus,
    int MaxBranches,
    int MaxMembers,
    bool IsTrial = false,
    DateTime? TrialEndsAt = null,
    decimal MonthlyPrice = 200m
);

public record RegisterTrialRequest(
    [Required] string GymName,
    [Required] string AdminFullName,
    [Required, EmailAddress] string AdminEmail,
    [Required, MinLength(6)] string AdminPassword,
    string? Slug,
    string? Phone,
    string? BranchName,
    string? City
);

public record TrialStatusResponse(
    bool IsTrial,
    string SubscriptionPlan,
    string SubscriptionStatus,
    DateTime? TrialEndsAt,
    int DaysRemaining,
    decimal MonthlyPrice,
    bool NoPaymentNeeded,
    bool CanCancelAnytime,
    string Message
);

public record CancelSubscriptionResponse(
    bool Success,
    string Status,
    string Message
);

