using GimXSoft.Api.Controllers;
using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using GimXSoft.Api.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace GimXSoft.Tests;

public class FakeTestFcmSender : IFcmSender
{
    public bool IsConfigured { get; set; } = true;
    public string ProjectId => "gimxsoft-test-project";
    public List<(string Token, FcmSendPayload Payload)> SentCalls { get; } = new();
    public Dictionary<string, NotificationDeliveryStatus> ForcedOutcomesByToken { get; } = new();

    public async Task<FcmTokenSendResult> SendSingleAsync(string token, FcmSendPayload payload, CancellationToken cancellationToken = default)
    {
        var results = await SendMulticastAsync(new[] { token }, payload, cancellationToken);
        return results[0];
    }

    public Task<IReadOnlyList<FcmTokenSendResult>> SendMulticastAsync(IReadOnlyList<string> tokens, FcmSendPayload payload, CancellationToken cancellationToken = default)
    {
        var list = new List<FcmTokenSendResult>();
        foreach (var tok in tokens)
        {
            SentCalls.Add((tok, payload));
            var status = ForcedOutcomesByToken.TryGetValue(tok, out var forced)
                ? forced
                : NotificationDeliveryStatus.AcceptedByFCM;

            if (status == NotificationDeliveryStatus.AcceptedByFCM)
            {
                list.Add(new FcmTokenSendResult(tok, NotificationDeliveryStatus.AcceptedByFCM, $"projects/test/messages/{Guid.NewGuid():N}", null, null, 200));
            }
            else if (status == NotificationDeliveryStatus.InvalidToken)
            {
                list.Add(new FcmTokenSendResult(tok, NotificationDeliveryStatus.InvalidToken, null, "UNREGISTERED", "Token unregistered.", 404));
            }
            else if (status == NotificationDeliveryStatus.RetryScheduled)
            {
                list.Add(new FcmTokenSendResult(tok, NotificationDeliveryStatus.RetryScheduled, null, "UNAVAILABLE", "Transient FCM outage.", 503));
            }
            else
            {
                list.Add(new FcmTokenSendResult(tok, NotificationDeliveryStatus.Failed, null, "FAILED", "Forced failure.", 400));
            }
        }
        return Task.FromResult<IReadOnlyList<FcmTokenSendResult>>(list);
    }
}

public class NotificationsAndFcmIntegrationTests
{
    private static ApplicationDbContext CreateContext(ICurrentTenantService tenantService, string dbName)
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(dbName)
            .Options;
        return new ApplicationDbContext(options, tenantService);
    }

    private static NotificationsController CreateController(
        ApplicationDbContext context,
        ICurrentTenantService tenantService,
        FakeTestFcmSender sender)
    {
        var dispatch = new NotificationDispatchService(context, sender, NullLogger<NotificationDispatchService>.Instance);
        return new NotificationsController(
            context,
            tenantService,
            dispatch,
            sender,
            new ConfigurationBuilder().Build(),
            NullLogger<NotificationsController>.Instance
        );
    }

    [Fact]
    public async Task RegisterDevice_RefreshToken_AndMaskTokenSecurity_WorksAndHidesRawToken()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var memberAId = Guid.NewGuid();
        var memberBId = Guid.NewGuid();

        var memberSession = new CurrentTenantService
        {
            TenantId = tenantId,
            BranchId = branchId,
            MemberId = memberAId,
            UserId = Guid.NewGuid(),
            UserRole = UserRole.Member.ToString()
        };

        using var context = CreateContext(memberSession, dbName);
        context.Tenants.Add(new Tenant { Id = tenantId, Name = "Titan Club", Slug = "titan" });
        context.Members.AddRange(
            new Member { Id = memberAId, TenantId = tenantId, BranchId = branchId, MemberCode = "M1", FirstName = "Alice", LastName = "Fit", Email = "alice@fit.com", Phone = "1001" },
            new Member { Id = memberBId, TenantId = tenantId, BranchId = branchId, MemberCode = "M2", FirstName = "Bob", LastName = "Fit", Email = "bob@fit.com", Phone = "1002" }
        );
        await context.SaveChangesAsync();

        var sender = new FakeTestFcmSender();
        var controller = CreateController(context, memberSession, sender);

        // Attempt to register passing MemberB ID while authenticated as MemberA -> server ignores client MemberId and binds to MemberA!
        var secretRawToken = "fcm_secret_token_abcdef1234567890xyz";
        var regAction = await controller.RegisterDevice(new RegisterDeviceRequest(
            FcmToken: secretRawToken,
            Platform: "Android",
            DeviceIdentifier: "pixel-9-device",
            DeviceLabel: "Pixel 9",
            MemberId: memberBId
        ));

        var ok = Assert.IsType<OkObjectResult>(regAction.Result);
        var dto = Assert.IsType<MemberDeviceDto>(ok.Value);
        Assert.Equal(memberAId, dto.MemberId);
        Assert.DoesNotContain(secretRawToken, dto.MaskedToken);
        Assert.Contains("...", dto.MaskedToken);

        // Token Refresh
        var newSecretToken = "fcm_refreshed_token_9999999999qqqq";
        var refreshAction = await controller.RefreshDeviceToken(new RefreshDeviceTokenRequest("pixel-9-device", newSecretToken));
        var refreshOk = Assert.IsType<OkObjectResult>(refreshAction.Result);
        var refreshDto = Assert.IsType<MemberDeviceDto>(refreshOk.Value);
        Assert.DoesNotContain(newSecretToken, refreshDto.MaskedToken);
        Assert.Equal("fcm_re...99qqqq", refreshDto.MaskedToken);

        // Deregister on logout
        var delRes = await controller.DeregisterDevice(dto.Id);
        Assert.IsType<OkObjectResult>(delRes);
        var inDb = await context.MemberDevices.FirstAsync(d => d.Id == dto.Id);
        Assert.False(inDb.IsActive);
    }

    [Fact]
    public async Task InvalidFcmToken_AutomaticallyDeactivatesDevice()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        var staff = new CurrentTenantService { TenantId = tenantId, UserId = Guid.NewGuid(), UserRole = UserRole.GymOwner.ToString() };

        using var context = CreateContext(staff, dbName);
        context.Tenants.Add(new Tenant { Id = tenantId, Name = "Apex Gym", Slug = "apex" });
        context.Members.Add(new Member { Id = memberId, TenantId = tenantId, BranchId = Guid.NewGuid(), MemberCode = "A1", FirstName = "Sam", LastName = "Lee", Email = "sam@apex.com", Phone = "555" });
        var deadDevice = new MemberDevice
        {
            TenantId = tenantId,
            MemberId = memberId,
            FcmToken = "expired_token_123456789",
            Platform = DevicePlatform.Web,
            DeviceIdentifier = "chrome-win",
            IsActive = true,
            NotificationPermissionGranted = true
        };
        context.MemberDevices.Add(deadDevice);
        await context.SaveChangesAsync();

        var sender = new FakeTestFcmSender();
        sender.ForcedOutcomesByToken[deadDevice.FcmToken] = NotificationDeliveryStatus.InvalidToken;
        var controller = CreateController(context, staff, sender);

        var res = await controller.SendNotification(new SendNotificationRequest(
            MemberId: memberId,
            Title: "Test",
            Body: "Hello {{MemberName}}"
        ));
        var ok = Assert.IsType<OkObjectResult>(res.Result);
        var batch = Assert.IsType<NotificationSendBatchResponse>(ok.Value);

        Assert.Equal(1, batch.InvalidTokenCount);
        Assert.Equal(0, batch.AcceptedByFcmCount);

        var updatedDevice = await context.MemberDevices.FirstAsync(d => d.Id == deadDevice.Id);
        Assert.False(updatedDevice.IsActive);
        Assert.NotNull(updatedDevice.InvalidatedAt);
    }

    [Fact]
    public async Task IdempotencyKey_PreventsDuplicateNotificationDispatch()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        var staff = new CurrentTenantService { TenantId = tenantId, UserId = Guid.NewGuid(), UserRole = UserRole.GymOwner.ToString() };

        using var context = CreateContext(staff, dbName);
        context.Tenants.Add(new Tenant { Id = tenantId, Name = "Pulse Gym", Slug = "pulse" });
        context.Members.Add(new Member { Id = memberId, TenantId = tenantId, BranchId = Guid.NewGuid(), MemberCode = "P1", FirstName = "Mia", LastName = "Kim", Email = "mia@pulse.com", Phone = "555" });
        context.MemberDevices.Add(new MemberDevice
        {
            TenantId = tenantId,
            MemberId = memberId,
            FcmToken = "valid_token_mia_1234567",
            Platform = DevicePlatform.iOS,
            DeviceIdentifier = "iphone-16",
            IsActive = true,
            NotificationPermissionGranted = true
        });
        await context.SaveChangesAsync();

        var sender = new FakeTestFcmSender();
        var controller = CreateController(context, staff, sender);

        var key = "idem_key_payment_001";
        await controller.SendNotification(new SendNotificationRequest(memberId, Title: "Payment", Body: "Paid ₹2000", IdempotencyKey: key));
        await controller.SendNotification(new SendNotificationRequest(memberId, Title: "Payment", Body: "Paid ₹2000", IdempotencyKey: key));

        Assert.Single(sender.SentCalls);
        Assert.Equal(1, await context.NotificationMessages.CountAsync(m => m.TenantId == tenantId));
    }

    [Fact]
    public async Task PartialCampaignFailure_RetriesOnlyFailedWithoutResendingAcceptedRecipients()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var staff = new CurrentTenantService { TenantId = tenantId, UserId = Guid.NewGuid(), UserRole = UserRole.GymOwner.ToString() };

        var m1 = new Member { Id = Guid.NewGuid(), TenantId = tenantId, BranchId = branchId, MemberCode = "C1", FirstName = "Ok", LastName = "User", Email = "ok@test.com", Phone = "1", Status = MemberStatus.Active };
        var m2 = new Member { Id = Guid.NewGuid(), TenantId = tenantId, BranchId = branchId, MemberCode = "C2", FirstName = "Retry", LastName = "User", Email = "retry@test.com", Phone = "2", Status = MemberStatus.Active };

        using var context = CreateContext(staff, dbName);
        context.Tenants.Add(new Tenant { Id = tenantId, Name = "Titan", Slug = "titan" });
        context.Members.AddRange(m1, m2);
        context.MemberDevices.AddRange(
            new MemberDevice { TenantId = tenantId, MemberId = m1.Id, FcmToken = "tok_ok_1234567890", Platform = DevicePlatform.Android, DeviceIdentifier = "dev1", IsActive = true, NotificationPermissionGranted = true },
            new MemberDevice { TenantId = tenantId, MemberId = m2.Id, FcmToken = "tok_flaky_12345678", Platform = DevicePlatform.Android, DeviceIdentifier = "dev2", IsActive = true, NotificationPermissionGranted = true }
        );
        await context.SaveChangesAsync();

        var sender = new FakeTestFcmSender();
        sender.ForcedOutcomesByToken["tok_flaky_12345678"] = NotificationDeliveryStatus.RetryScheduled;
        var controller = CreateController(context, staff, sender);

        var createRes = await controller.CreateCampaign(new CreateNotificationCampaignRequest(
            Name: "Summer Boot Camp",
            AudienceSegment: "AllActiveMembers",
            Title: "Camp Starts Tomorrow",
            Body: "Bring water and towel!"
        ));
        var created = Assert.IsType<CreatedAtActionResult>(createRes.Result);
        var campDto = Assert.IsType<NotificationCampaignDto>(created.Value);

        Assert.Equal("PartiallyFailed", campDto.Status);
        Assert.Equal(1, campDto.AcceptedByFcmCount);
        Assert.Equal(1, campDto.RetryScheduledCount);
        Assert.Equal(2, sender.SentCalls.Count);

        // Now transient FCM outage recovers -> Resume retries ONLY m2
        sender.ForcedOutcomesByToken["tok_flaky_12345678"] = NotificationDeliveryStatus.AcceptedByFCM;
        var resumeRes = await controller.ResumeCampaign(campDto.Id);
        var resumeOk = Assert.IsType<OkObjectResult>(resumeRes.Result);
        var resumedDto = Assert.IsType<NotificationCampaignDto>(resumeOk.Value);

        Assert.Equal("Completed", resumedDto.Status);
        Assert.Equal(2, resumedDto.AcceptedByFcmCount);
        Assert.Equal(3, sender.SentCalls.Count); // Only 1 extra call for m2!
        Assert.Equal(1, sender.SentCalls.Count(c => c.Token == "tok_ok_1234567890"));
    }

    [Fact]
    public void TemplateValidation_RejectsHtmlScriptsUnsafeDeepLinksAndUnknownVariables()
    {
        var xss = NotificationTemplateRenderer.Validate("Hi <script>alert(1)</script>", "Body", "/member/workouts", null);
        Assert.False(xss.IsValid);

        var badLink = NotificationTemplateRenderer.Validate("Title", "Body", "javascript:alert(1)", null);
        Assert.False(badLink.IsValid);

        var badVar = NotificationTemplateRenderer.Validate("Hello {{UnknownField}}", "Body", "/member/workouts", null);
        Assert.False(badVar.IsValid);
        Assert.Contains("UnknownField", badVar.UnsupportedVariables);

        var valid = NotificationTemplateRenderer.Validate("Hello {{MemberName}}", "Your {{WorkoutName}} at {{GymName}} is ready!", "/member/workouts", null);
        Assert.True(valid.IsValid);
        Assert.Contains("MemberName", valid.DetectedVariables);
    }

    [Fact]
    public async Task BackgroundScheduler_RespectsPerTenantEnablementAndDeduplicatesRetries()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantA = Guid.NewGuid();
        var tenantB = Guid.NewGuid();
        var sender = new FakeTestFcmSender();

        var services = new ServiceCollection();
        services.AddDbContext<ApplicationDbContext>(opt => opt.UseInMemoryDatabase(dbName));
        services.AddSingleton<IFcmSender>(sender);
        services.AddScoped<INotificationDispatchService, NotificationDispatchService>();
        services.AddLogging();
        using var provider = services.BuildServiceProvider();

        using (var scope = provider.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            var branchA = Guid.NewGuid();
            var branchB = Guid.NewGuid();
            var mA = new Member { Id = Guid.NewGuid(), TenantId = tenantA, BranchId = branchA, MemberCode = "TA1", FirstName = "A", LastName = "Member", Email = "a@a.com", Phone = "1", Status = MemberStatus.Active };
            var mB = new Member { Id = Guid.NewGuid(), TenantId = tenantB, BranchId = branchB, MemberCode = "TB1", FirstName = "B", LastName = "Member", Email = "b@b.com", Phone = "2", Status = MemberStatus.Active };

            db.Tenants.AddRange(
                new Tenant { Id = tenantA, Name = "Tenant A", Slug = "a", IsActive = true },
                new Tenant { Id = tenantB, Name = "Tenant B", Slug = "b", IsActive = true }
            );
            db.Members.AddRange(mA, mB);
            db.MemberDevices.AddRange(
                new MemberDevice { TenantId = tenantA, MemberId = mA.Id, FcmToken = "token_tenant_A_12345", Platform = DevicePlatform.Android, DeviceIdentifier = "da1", IsActive = true, NotificationPermissionGranted = true },
                new MemberDevice { TenantId = tenantB, MemberId = mB.Id, FcmToken = "token_tenant_B_12345", Platform = DevicePlatform.Android, DeviceIdentifier = "db1", IsActive = true, NotificationPermissionGranted = true }
            );
            db.MemberWorkoutSchedules.AddRange(
                new MemberWorkoutSchedule { TenantId = tenantA, MemberId = mA.Id, DayOfWeek = "Monday", RoutineTitle = "Push Day A", IsActive = true },
                new MemberWorkoutSchedule { TenantId = tenantB, MemberId = mB.Id, DayOfWeek = "Monday", RoutineTitle = "Push Day B", IsActive = true }
            );
            db.NotificationAutomationRules.AddRange(
                new NotificationAutomationRule { TenantId = tenantA, Name = "Daily A", WorkflowType = NotificationAutomationWorkflow.DailyWorkoutReminder, ScheduleExpression = "00:00", TimeZoneId = "UTC", IsEnabled = true },
                new NotificationAutomationRule { TenantId = tenantB, Name = "Daily B Disabled", WorkflowType = NotificationAutomationWorkflow.DailyWorkoutReminder, ScheduleExpression = "00:00", TimeZoneId = "UTC", IsEnabled = false }
            );
            await db.SaveChangesAsync();
        }

        var scheduler = new NotificationSchedulerBackgroundService(provider, NullLogger<NotificationSchedulerBackgroundService>.Instance);

        // Execute cycle twice
        await scheduler.RunSingleCycleAsync();
        await scheduler.RunSingleCycleAsync();

        // Only Tenant A's member receives 1 notification (Tenant B's rule is disabled; second cycle deduplicated!)
        Assert.Single(sender.SentCalls);
        Assert.Equal("token_tenant_A_12345", sender.SentCalls[0].Token);
    }

    [Fact]
    public async Task MemberPortal_DeepLinkOwnership_BlocksAccessingAnotherMembersWorkout()
    {
        var dbName = Guid.NewGuid().ToString();
        var tenantId = Guid.NewGuid();
        var memberA = Guid.NewGuid();
        var memberB = Guid.NewGuid();
        var scheduleB = new MemberWorkoutSchedule
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            MemberId = memberB,
            DayOfWeek = "Tuesday",
            RoutineTitle = "Private Routine B",
            IsActive = true
        };

        var memberAService = new CurrentTenantService { TenantId = tenantId, MemberId = memberA, UserRole = UserRole.Member.ToString() };
        using var context = CreateContext(memberAService, dbName);
        context.MemberWorkoutSchedules.Add(scheduleB);
        await context.SaveChangesAsync();

        var portal = new MemberPortalController(context, memberAService);
        var result = await portal.GetMyWorkoutDetail(scheduleB.Id);

        Assert.IsType<ForbidResult>(result.Result);
    }
}
