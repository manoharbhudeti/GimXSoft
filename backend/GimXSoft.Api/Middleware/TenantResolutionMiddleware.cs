using System.Security.Claims;
using GimXSoft.Api.Services;

namespace GimXSoft.Api.Middleware;

public class TenantResolutionMiddleware
{
    private readonly RequestDelegate _next;
    private readonly ILogger<TenantResolutionMiddleware> _logger;

    public TenantResolutionMiddleware(RequestDelegate next, ILogger<TenantResolutionMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(HttpContext context, ICurrentTenantService tenantService)
    {
        // 1. Resolve Tenant, User, Role, Branch, and Member exclusively from validated JWT Claims.
        // Never trust TenantId or MemberId supplied by an unauthenticated client.
        var user = context.User;
        if (user.Identity?.IsAuthenticated == true)
        {
            var tenantClaim = user.FindFirst("tenant_id")?.Value;
            if (!string.IsNullOrEmpty(tenantClaim) && Guid.TryParse(tenantClaim, out var tenantGuid))
            {
                tenantService.SetTenant(tenantGuid);
            }

            var userGuidClaim = user.FindFirst(ClaimTypes.NameIdentifier)?.Value
                ?? user.FindFirst("sub")?.Value;
            if (!string.IsNullOrEmpty(userGuidClaim) && Guid.TryParse(userGuidClaim, out var userGuid))
            {
                tenantService.UserId = userGuid;
            }

            tenantService.UserRole = user.FindFirst(ClaimTypes.Role)?.Value;

            var branchClaim = user.FindFirst("branch_id")?.Value;
            if (!string.IsNullOrEmpty(branchClaim) && Guid.TryParse(branchClaim, out var branchGuid))
            {
                tenantService.SetBranch(branchGuid);
            }

            var memberClaim = user.FindFirst("member_id")?.Value;
            if (!string.IsNullOrEmpty(memberClaim) && Guid.TryParse(memberClaim, out var memberGuid))
            {
                tenantService.MemberId = memberGuid;
            }

            // Multi-branch staff (without a single locked branch_id claim) may scope active branch via header.
            if (!tenantService.BranchId.HasValue &&
                context.Request.Headers.TryGetValue("X-Branch-Id", out var headerBranch) &&
                Guid.TryParse(headerBranch.ToString(), out var headerBranchGuid))
            {
                tenantService.SetBranch(headerBranchGuid);
            }
        }

        await _next(context);
    }
}

