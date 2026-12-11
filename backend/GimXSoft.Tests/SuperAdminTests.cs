using System.Reflection;
using System.Text;
using GimXSoft.Api.Controllers;
using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using GimXSoft.Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Xunit;

namespace GimXSoft.Tests;

public class SuperAdminTests
{
    private static ApplicationDbContext CreateContext(string dbName, ICurrentTenantService? tenantService = null)
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(dbName)
            .Options;
        return new ApplicationDbContext(options, tenantService ?? new CurrentTenantService());
    }

    private static ITokenService CreateTokenService()
    {
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["Jwt:Key"] = "GimXSoft_Test_Key_For_Unit_Tests_At_Least_32_Bytes_Long!",
                ["Jwt:Issuer"] = "GimXSoft.Api",
                ["Jwt:Audience"] = "GimXSoft.Client",
                ["Jwt:ExpireMinutes"] = "120"
            })
            .Build();
        return new TokenService(config);
    }

    [Fact]
    public void SuperAdminController_EnforcesSuperAdminRoleAuthorizeAttribute()
    {
        var attr = typeof(SuperAdminController).GetCustomAttribute<AuthorizeAttribute>();
        Assert.NotNull(attr);
        Assert.Equal("SuperAdmin", attr!.Roles);
    }

    [Fact]
    public async Task Seed_CreatesSuperAdmin_AndAuthLoginAcceptsSuperAdminAndGymAdminCredentials()
    {
        var dbName = Guid.NewGuid().ToString();
        await using var context = CreateContext(dbName);
        await DbInitializer.SeedAsync(context);

        var auth = new AuthController(context, CreateTokenService(), new CurrentTenantService());

        // 1. Default GYM admin sign in
        var gymLogin = await auth.Login(new LoginRequest("admin@titanfit.com", "Admin123!"));
        var gymOk = Assert.IsType<OkObjectResult>(gymLogin.Result);
        var gymPayload = Assert.IsType<LoginResponse>(gymOk.Value);
        Assert.Equal("GymOwner", gymPayload.User.Role);
        Assert.Equal("titan-fitness", gymPayload.Tenant.Slug);

        // 2. Super Admin sign in with userid 'superadmin' and password 'pw'
        var saLogin = await auth.Login(new LoginRequest("superadmin", "pw"));
        var saOk = Assert.IsType<OkObjectResult>(saLogin.Result);
        var saPayload = Assert.IsType<LoginResponse>(saOk.Value);
        Assert.Equal("SuperAdmin", saPayload.User.Role);
        Assert.Equal("superadmin", saPayload.User.Email);
        Assert.Equal("gimxsoft-hq", saPayload.Tenant.Slug);
    }

    [Fact]
    public async Task Overview_Onboard_ToggleStatus_ResetKey_SettleInvoice_AndCsvExport_WorkEndToEnd()
    {
        var dbName = Guid.NewGuid().ToString();
        await using var context = CreateContext(dbName);
        await DbInitializer.SeedAsync(context);

        var controller = new SuperAdminController(context);

        // Overview excludes gimxsoft-hq
        var initialOverview = Assert.IsType<OkObjectResult>((await controller.GetOverview()).Result);
        var initialData = Assert.IsType<SuperAdminOverviewResponse>(initialOverview.Value);
        Assert.DoesNotContain(initialData.Tenants, t => t.Slug == "gimxsoft-hq");
        Assert.True(initialData.Tenants.Count >= 1);

        // Onboard a new customer tenant
        var onboardRes = await controller.OnboardTenant(new OnboardTenantRequest(
            AdminName: "Rohan Kulkarni",
            ClubName: "Iron Forge Studio",
            AdminEmail: "rohan@ironforge.in",
            Phone: "+91 98452 11890",
            PlanTier: "Pro (₹2,000)"
        ));
        var onboardOk = Assert.IsType<OkObjectResult>(onboardRes.Result);
        var onboarded = Assert.IsType<OnboardTenantResponse>(onboardOk.Value);
        Assert.Equal("Iron Forge Studio", onboarded.Tenant.GymName);
        Assert.NotNull(onboarded.Invoice);
        Assert.Equal("Settled", onboarded.Invoice!.Status);

        // Suspend then reactivate tenant
        var suspendRes = Assert.IsType<OkObjectResult>((await controller.ToggleTenantStatus(onboarded.Tenant.Id)).Result);
        var suspended = Assert.IsType<ToggleTenantStatusResponse>(suspendRes.Value);
        Assert.False(suspended.IsActive);
        Assert.Equal("Suspended", suspended.Status);

        var reactivateRes = Assert.IsType<OkObjectResult>((await controller.ToggleTenantStatus(onboarded.Tenant.Id)).Result);
        var reactivated = Assert.IsType<ToggleTenantStatusResponse>(reactivateRes.Value);
        Assert.True(reactivated.IsActive);
        Assert.Equal("Active", reactivated.Status);

        // Reset key updates owner's password hash
        var resetRes = Assert.IsType<OkObjectResult>((await controller.ResetTenantKey(onboarded.Tenant.Id)).Result);
        var resetPayload = Assert.IsType<ResetTenantKeyResponse>(resetRes.Value);
        Assert.StartsWith("GimX#", resetPayload.TemporaryKey);

        // Past Due invoice settlement restores active state
        var pastDueInvoice = new PlatformSaaSInvoice
        {
            TenantId = onboarded.Tenant.Id,
            InvoiceNumber = "SAAS-TEST-99",
            AdminName = "Rohan Kulkarni",
            GymName = "Iron Forge Studio",
            Channel = "Razorpay Card",
            Amount = 2360m,
            Status = "Past Due"
        };
        context.PlatformSaaSInvoices.Add(pastDueInvoice);
        await context.SaveChangesAsync();

        var settleRes = Assert.IsType<OkObjectResult>((await controller.SettleInvoice(pastDueInvoice.Id)).Result);
        var settled = Assert.IsType<SettleInvoiceResponse>(settleRes.Value);
        Assert.Equal("Settled", settled.Status);

        // CSV Export excludes HQ tenant and contains onboarded tenant
        var csvFile = Assert.IsType<FileContentResult>(await controller.ExportCsv());
        var csvText = Encoding.UTF8.GetString(csvFile.FileContents);
        Assert.Contains("Iron Forge Studio", csvText);
        Assert.DoesNotContain("gimxsoft-hq", csvText);
    }
}
