using System.Text.Json;
using GimXSoft.Api.Data;
using GimXSoft.Api.DTOs;
using GimXSoft.Api.Entities;
using GimXSoft.Api.Hubs;
using GimXSoft.Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Controllers;

[ApiController]
[Route("api/notifications")]
public class NotificationsController : ControllerBase
{
    private readonly ApplicationDbContext _context;
    private readonly ICurrentTenantService _tenantService;
    private readonly INotificationDispatchService _dispatchService;
    private readonly IFcmSender _fcmSender;
    private readonly IConfiguration _configuration;
    private readonly IHubContext<NotificationHub, INotificationHubClient>? _hubContext;
    private readonly ILogger<NotificationsController> _logger;

    public NotificationsController(
        ApplicationDbContext context,
        ICurrentTenantService tenantService,
        INotificationDispatchService dispatchService,
        IFcmSender fcmSender,
        IConfiguration configuration,
        ILogger<NotificationsController> logger,
        IHubContext<NotificationHub, INotificationHubClient>? hubContext = null)
    {
        _context = context;
        _tenantService = tenantService;
        _dispatchService = dispatchService;
        _fcmSender = fcmSender;
        _configuration = configuration;
        _logger = logger;
        _hubContext = hubContext;
    }

    private bool IsMemberCaller() =>
        string.Equals(_tenantService.UserRole, UserRole.Member.ToString(), StringComparison.OrdinalIgnoreCase);

    private Guid? ResolveMemberScopeOrForbid(Guid? requestedMemberId)
    {
        if (IsMemberCaller())
        {
            return _tenantService.MemberId;
        }
        return requestedMemberId;
    }

    private static string ResolveEffectiveValue(string? dbVal, string? configVal) =>
        !string.IsNullOrWhiteSpace(dbVal) ? dbVal : (configVal ?? string.Empty);

    // =========================================================================
    // 1. Firebase Client & Tenant Integration Configuration
    // =========================================================================

    /// <summary>
    /// Returns ONLY public Firebase Web SDK fields for service-worker / client push initialization.
    /// Private Admin SDK credentials are never exposed.
    /// </summary>
    [HttpGet("client-config")]
    [AllowAnonymous]
    public async Task<ActionResult<FirebaseClientConfigDto>> GetClientConfig()
    {
        FirebaseIntegration? integration = null;
        if (_tenantService.TenantId.HasValue)
        {
            integration = await _context.FirebaseIntegrations
                .FirstOrDefaultAsync(f => f.TenantId == _tenantService.TenantId.Value);
        }

        var projectId = ResolveEffectiveValue(integration?.ProjectId, _configuration["Firebase:ProjectId"]);
        var vapid = ResolveEffectiveValue(integration?.WebVapidKey, _configuration["Firebase:WebVapidKey"]);
        var apiKey = ResolveEffectiveValue(integration?.WebApiKey, _configuration["Firebase:WebApiKey"]);
        var appId = ResolveEffectiveValue(integration?.WebAppId, _configuration["Firebase:WebAppId"]);
        var senderId = ResolveEffectiveValue(integration?.MessagingSenderId, _configuration["Firebase:MessagingSenderId"]);
        var authDomain = ResolveEffectiveValue(integration?.AuthDomain, _configuration["Firebase:AuthDomain"]);
        var storageBucket = ResolveEffectiveValue(integration?.StorageBucket, _configuration["Firebase:StorageBucket"]);

        var isConfigured = !string.IsNullOrWhiteSpace(projectId) &&
                           !string.IsNullOrWhiteSpace(apiKey) &&
                           !string.IsNullOrWhiteSpace(appId) &&
                           !string.IsNullOrWhiteSpace(senderId);

        return Ok(new FirebaseClientConfigDto(
            isConfigured,
            projectId,
            vapid,
            apiKey,
            appId,
            senderId,
            authDomain,
            storageBucket
        ));
    }

    [HttpGet("config")]
    [Authorize]
    public async Task<ActionResult<FirebaseIntegrationDto>> GetIntegrationConfig()
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var integration = await _context.FirebaseIntegrations.FirstOrDefaultAsync(f => f.TenantId == tenantId);
        if (integration == null)
        {
            var archivedCount = await _context.WhatsAppMessages.CountAsync(w => w.TenantId == tenantId);
            integration = new FirebaseIntegration
            {
                TenantId = tenantId,
                ProjectId = _configuration["Firebase:ProjectId"] ?? string.Empty,
                WebVapidKey = _configuration["Firebase:WebVapidKey"] ?? string.Empty,
                WebApiKey = _configuration["Firebase:WebApiKey"] ?? string.Empty,
                WebAppId = _configuration["Firebase:WebAppId"] ?? string.Empty,
                MessagingSenderId = _configuration["Firebase:MessagingSenderId"] ?? string.Empty,
                AuthDomain = _configuration["Firebase:AuthDomain"] ?? string.Empty,
                StorageBucket = _configuration["Firebase:StorageBucket"] ?? string.Empty,
                HealthStatus = _fcmSender.IsConfigured ? "READY" : "AWAITING_CREDENTIALS",
                LegacyWhatsAppMessagesArchived = archivedCount,
                IsEnabled = true
            };
            _context.FirebaseIntegrations.Add(integration);
            await _context.SaveChangesAsync();
        }

        return Ok(MapIntegrationDto(integration));
    }

    [HttpPut("config")]
    [Authorize]
    public async Task<ActionResult<FirebaseIntegrationDto>> UpdateIntegrationConfig([FromBody] UpdateFirebaseIntegrationRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var integration = await _context.FirebaseIntegrations.FirstOrDefaultAsync(f => f.TenantId == tenantId);
        if (integration == null)
        {
            integration = new FirebaseIntegration { TenantId = tenantId };
            _context.FirebaseIntegrations.Add(integration);
        }

        if (request.ProjectId != null) integration.ProjectId = request.ProjectId.Trim();
        if (request.WebVapidKey != null) integration.WebVapidKey = request.WebVapidKey.Trim();
        if (request.WebApiKey != null) integration.WebApiKey = request.WebApiKey.Trim();
        if (request.WebAppId != null) integration.WebAppId = request.WebAppId.Trim();
        if (request.MessagingSenderId != null) integration.MessagingSenderId = request.MessagingSenderId.Trim();
        if (request.AuthDomain != null) integration.AuthDomain = request.AuthDomain.Trim();
        if (request.StorageBucket != null) integration.StorageBucket = request.StorageBucket.Trim();
        if (request.AndroidConfigured.HasValue) integration.AndroidConfigured = request.AndroidConfigured.Value;
        if (request.IosConfigured.HasValue) integration.IosConfigured = request.IosConfigured.Value;
        if (request.WebPushConfigured.HasValue) integration.WebPushConfigured = request.WebPushConfigured.Value;
        if (!string.IsNullOrWhiteSpace(request.DefaultTimeZoneId)) integration.DefaultTimeZoneId = request.DefaultTimeZoneId.Trim();
        if (request.IsEnabled.HasValue) integration.IsEnabled = request.IsEnabled.Value;

        integration.HealthStatus = _fcmSender.IsConfigured ? "READY" : "AWAITING_CREDENTIALS";
        integration.LastSyncedAtUtc = DateTime.UtcNow;
        integration.UpdatedAtUtc = DateTime.UtcNow;

        await _context.SaveChangesAsync();
        return Ok(MapIntegrationDto(integration));
    }

    // =========================================================================
    // 2. Member Device Registration & Token Management
    // =========================================================================

    [HttpPost("devices/register")]
    [Authorize]
    public async Task<ActionResult<MemberDeviceDto>> RegisterDevice([FromBody] RegisterDeviceRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        if (!Enum.TryParse<DevicePlatform>(request.Platform, true, out var platform))
        {
            return BadRequest(new ProblemDetails
            {
                Title = "Invalid Platform",
                Detail = "Platform must be Android, iOS, or Web.",
                Status = 400
            });
        }

        // Strict server-side identity enforcement: Members can ONLY bind tokens to their own JWT MemberId.
        var targetMemberId = IsMemberCaller()
            ? _tenantService.MemberId
            : (request.MemberId ?? _tenantService.MemberId);

        if (!targetMemberId.HasValue)
        {
            return BadRequest(new ProblemDetails
            {
                Title = "Member Identity Required",
                Detail = "No MemberId is associated with the current user or request.",
                Status = 400
            });
        }

        var member = await _context.Members
            .FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == targetMemberId.Value);
        if (member == null)
        {
            return NotFound(new ProblemDetails
            {
                Title = "Member Not Found",
                Detail = "Member does not exist inside the current tenant.",
                Status = 404
            });
        }

        var tokenTrimmed = request.FcmToken.Trim();
        if (tokenTrimmed.Length < 12)
        {
            return BadRequest(new ProblemDetails
            {
                Title = "Invalid FCM Token",
                Detail = "Provided FCM registration token is too short or malformed.",
                Status = 400
            });
        }

        var deviceIdentifier = request.DeviceIdentifier.Trim();
        var now = DateTime.UtcNow;

        var device = await _context.MemberDevices.FirstOrDefaultAsync(d =>
            d.TenantId == tenantId &&
            d.MemberId == member.Id &&
            d.DeviceIdentifier == deviceIdentifier);

        if (device == null)
        {
            device = new MemberDevice
            {
                TenantId = tenantId,
                BranchId = member.BranchId,
                MemberId = member.Id,
                FcmToken = tokenTrimmed,
                Platform = platform,
                DeviceIdentifier = deviceIdentifier,
                DeviceLabel = request.DeviceLabel?.Trim(),
                AppVersion = request.AppVersion?.Trim(),
                IsActive = true,
                NotificationPermissionGranted = request.NotificationPermissionGranted,
                LastTokenRefreshAt = now,
                LastSeenAt = now,
                CreatedAt = now,
                UpdatedAt = now
            };
            _context.MemberDevices.Add(device);
        }
        else
        {
            device.FcmToken = tokenTrimmed;
            device.Platform = platform;
            device.DeviceLabel = request.DeviceLabel?.Trim() ?? device.DeviceLabel;
            device.AppVersion = request.AppVersion?.Trim() ?? device.AppVersion;
            device.IsActive = true;
            device.NotificationPermissionGranted = request.NotificationPermissionGranted;
            device.InvalidatedAt = null;
            device.InvalidationReason = null;
            device.LastTokenRefreshAt = now;
            device.LastSeenAt = now;
            device.UpdatedAt = now;
        }

        // Ensure default consent & preference exist for the member when granting permission
        await EnsureMemberConsentAndPrefAsync(tenantId, member.Id, request.NotificationPermissionGranted);
        await _context.SaveChangesAsync();

        _logger.LogInformation(
            "Registered FCM device {DeviceId} ({Platform}, Token={MaskedToken}) for Member {MemberId} in Tenant {TenantId}.",
            device.Id, platform, FirebaseAdminFcmSender.MaskToken(device.FcmToken), member.Id, tenantId);

        if (_hubContext != null)
        {
            await _hubContext.Clients.Group($"Tenant_{tenantId}").DeviceRegistryChanged(member.Id, platform.ToString(), device.IsActive);
        }

        return Ok(MapDeviceDto(device, $"{member.FirstName} {member.LastName}".Trim()));
    }

    [HttpPut("devices/token")]
    [Authorize]
    public async Task<ActionResult<MemberDeviceDto>> RefreshDeviceToken([FromBody] RefreshDeviceTokenRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var query = _context.MemberDevices.Where(d => d.TenantId == tenantId && d.DeviceIdentifier == request.DeviceIdentifier.Trim());
        if (IsMemberCaller())
        {
            if (!_tenantService.MemberId.HasValue) return Forbid();
            query = query.Where(d => d.MemberId == _tenantService.MemberId.Value);
        }

        var device = await query.FirstOrDefaultAsync();
        if (device == null && !string.IsNullOrWhiteSpace(request.OldFcmToken))
        {
            var oldTok = request.OldFcmToken.Trim();
            var fallbackQuery = _context.MemberDevices.Where(d => d.TenantId == tenantId && d.FcmToken == oldTok);
            if (IsMemberCaller()) fallbackQuery = fallbackQuery.Where(d => d.MemberId == _tenantService.MemberId!.Value);
            device = await fallbackQuery.FirstOrDefaultAsync();
        }

        if (device == null) return NotFound(new { message = "Registered device not found for token refresh." });

        var now = DateTime.UtcNow;
        device.FcmToken = request.NewFcmToken.Trim();
        device.IsActive = true;
        device.InvalidatedAt = null;
        device.InvalidationReason = null;
        if (request.NotificationPermissionGranted.HasValue)
        {
            device.NotificationPermissionGranted = request.NotificationPermissionGranted.Value;
        }
        device.LastTokenRefreshAt = now;
        device.LastSeenAt = now;
        device.UpdatedAt = now;

        await _context.SaveChangesAsync();

        var member = await _context.Members.FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == device.MemberId);
        return Ok(MapDeviceDto(device, member != null ? $"{member.FirstName} {member.LastName}".Trim() : "Member"));
    }

    [HttpGet("devices")]
    [Authorize]
    public async Task<ActionResult<List<MemberDeviceDto>>> GetDevices([FromQuery] Guid? memberId = null, [FromQuery] string? platform = null, [FromQuery] bool activeOnly = false)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var scopedMemberId = ResolveMemberScopeOrForbid(memberId);
        if (IsMemberCaller() && !scopedMemberId.HasValue) return Forbid();

        var query = _context.MemberDevices
            .Include(d => d.Member)
            .Where(d => d.TenantId == tenantId);

        if (scopedMemberId.HasValue)
        {
            query = query.Where(d => d.MemberId == scopedMemberId.Value);
        }

        if (!string.IsNullOrWhiteSpace(platform) && Enum.TryParse<DevicePlatform>(platform, true, out var parsedPlatform))
        {
            query = query.Where(d => d.Platform == parsedPlatform);
        }

        if (activeOnly)
        {
            query = query.Where(d => d.IsActive && d.NotificationPermissionGranted);
        }

        var devices = await query.OrderByDescending(d => d.LastSeenAt).ToListAsync();
        return Ok(devices.Select(d => MapDeviceDto(d, d.Member != null ? $"{d.Member.FirstName} {d.Member.LastName}".Trim() : "Member")).ToList());
    }

    [HttpDelete("devices/{id:guid}")]
    [Authorize]
    public async Task<IActionResult> DeregisterDevice(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var device = await _context.MemberDevices.FirstOrDefaultAsync(d => d.TenantId == tenantId && d.Id == id);
        if (device == null) return NotFound();

        if (IsMemberCaller() && device.MemberId != _tenantService.MemberId)
        {
            return Forbid();
        }

        device.IsActive = false;
        device.InvalidatedAt = DateTime.UtcNow;
        device.InvalidationReason = "Deregistered by user";
        device.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync();

        if (_hubContext != null)
        {
            await _hubContext.Clients.Group($"Tenant_{tenantId}").DeviceRegistryChanged(device.MemberId, device.Platform.ToString(), false);
        }

        return Ok(new { success = true, message = "Device deregistered cleanly." });
    }

    // =========================================================================
    // 3. Notifications Send, Test & History
    // =========================================================================

    [HttpPost("send")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> SendNotification([FromBody] SendNotificationRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        NotificationTemplate? template = null;
        if (request.TemplateId.HasValue)
        {
            template = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.Id == request.TemplateId.Value);
        }
        else if (!string.IsNullOrWhiteSpace(request.TemplateCode))
        {
            template = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.TemplateCode == request.TemplateCode.Trim());
        }

        var category = template?.Category ??
                       (Enum.TryParse<NotificationTemplateCategory>(request.Category, true, out var c) ? c : NotificationTemplateCategory.CustomNotification);
        var title = !string.IsNullOrWhiteSpace(request.Title) ? request.Title : (template?.NotificationTitle ?? string.Empty);
        var body = !string.IsNullOrWhiteSpace(request.Body) ? request.Body : (template?.NotificationBody ?? string.Empty);
        var deepLink = !string.IsNullOrWhiteSpace(request.DeepLink) ? request.DeepLink : template?.DeepLink;
        var imageUrl = !string.IsNullOrWhiteSpace(request.ImageUrl) ? request.ImageUrl : template?.ImageUrl;

        var validation = NotificationTemplateRenderer.Validate(title, body, deepLink, imageUrl);
        if (!validation.IsValid)
        {
            return BadRequest(new ProblemDetails { Title = "Notification Validation Failed", Detail = validation.ErrorMessage, Status = 400 });
        }

        var idempotencyKey = request.IdempotencyKey ?? Request?.Headers["Idempotency-Key"].FirstOrDefault();

        var response = await _dispatchService.SendToMemberAsync(
            tenantId: tenantId,
            memberId: request.MemberId,
            category: category,
            title: title,
            body: body,
            imageUrl: imageUrl,
            deepLink: validation.SanitizedDeepLink,
            templateId: template?.Id,
            templateCode: template?.TemplateCode ?? request.TemplateCode,
            variables: request.Variables,
            idempotencyKey: idempotencyKey,
            createdByUserId: _tenantService.UserId,
            scheduledForUtc: request.ScheduledForUtc
        );

        return Ok(response);
    }

    [HttpPost("test")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> SendTestNotification([FromBody] SendTestNotificationRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var targetMemberId = IsMemberCaller()
            ? _tenantService.MemberId
            : (request.MemberId ?? _tenantService.MemberId);

        if (!targetMemberId.HasValue)
        {
            var fallbackDevice = await _context.MemberDevices
                .Where(d => d.TenantId == tenantId && d.IsActive && d.NotificationPermissionGranted)
                .OrderByDescending(d => d.LastSeenAt)
                .FirstOrDefaultAsync();
            targetMemberId = fallbackDevice?.MemberId;
        }

        if (!targetMemberId.HasValue)
        {
            return BadRequest(new ProblemDetails
            {
                Title = "No Registered Target Device",
                Detail = "Select a member with an active registered Firebase device token to send a test push.",
                Status = 400
            });
        }

        var title = !string.IsNullOrWhiteSpace(request.Title) ? request.Title : "GIMXSOFT Push Test — {{MemberName}}";
        var body = !string.IsNullOrWhiteSpace(request.Body)
            ? request.Body
            : "Firebase Cloud Messaging test push from {{GymName}}. Tap to open Notification Center.";

        var validation = NotificationTemplateRenderer.Validate(title, body, request.DeepLink ?? "/member/notifications", null);
        if (!validation.IsValid)
        {
            return BadRequest(new ProblemDetails { Title = "Validation Error", Detail = validation.ErrorMessage, Status = 400 });
        }

        var res = await _dispatchService.SendToMemberAsync(
            tenantId: tenantId,
            memberId: targetMemberId.Value,
            category: NotificationTemplateCategory.CustomNotification,
            title: title,
            body: body,
            deepLink: validation.SanitizedDeepLink ?? "/member/notifications",
            createdByUserId: _tenantService.UserId,
            isTest: true,
            targetDeviceId: request.DeviceId
        );

        return Ok(res);
    }

    [HttpGet("history")]
    [Authorize]
    public async Task<ActionResult<List<NotificationMessageDto>>> GetHistory(
        [FromQuery] Guid? memberId = null,
        [FromQuery] string? status = null,
        [FromQuery] string? category = null,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 50)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var scopedMemberId = ResolveMemberScopeOrForbid(memberId);
        if (IsMemberCaller() && !scopedMemberId.HasValue) return Forbid();

        var query = _context.NotificationMessages
            .Include(m => m.Member)
            .Include(m => m.MemberDevice)
            .Where(m => m.TenantId == tenantId);

        if (scopedMemberId.HasValue)
        {
            query = query.Where(m => m.MemberId == scopedMemberId.Value);
        }

        if (!string.IsNullOrWhiteSpace(status) && Enum.TryParse<NotificationDeliveryStatus>(status, true, out var parsedStatus))
        {
            query = query.Where(m => m.Status == parsedStatus);
        }

        if (!string.IsNullOrWhiteSpace(category) && Enum.TryParse<NotificationTemplateCategory>(category, true, out var parsedCat))
        {
            query = query.Where(m => m.Category == parsedCat);
        }

        page = Math.Max(1, page);
        pageSize = Math.Clamp(pageSize, 1, 200);

        var totalCount = await query.CountAsync();
        if (Response != null)
        {
            Response.Headers["X-Total-Count"] = totalCount.ToString();
        }

        var rows = await query
            .OrderByDescending(m => m.CreatedAtUtc)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync();

        return Ok(rows.Select(r => NotificationDispatchService.ToDto(
            r,
            r.Member != null ? $"{r.Member.FirstName} {r.Member.LastName}".Trim() : "Member",
            r.MemberDevice?.Platform.ToString()
        )).ToList());
    }

    [HttpGet("{id:guid}")]
    [Authorize]
    public async Task<ActionResult<NotificationMessageDto>> GetNotificationById(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var msg = await _context.NotificationMessages
            .Include(m => m.Member)
            .Include(m => m.MemberDevice)
            .FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == id);

        if (msg == null) return NotFound();
        if (IsMemberCaller() && msg.MemberId != _tenantService.MemberId) return Forbid();

        return Ok(NotificationDispatchService.ToDto(
            msg,
            msg.Member != null ? $"{msg.Member.FirstName} {msg.Member.LastName}".Trim() : "Member",
            msg.MemberDevice?.Platform.ToString()
        ));
    }

    [HttpPost("{id:guid}/mark-read")]
    [Authorize]
    public async Task<IActionResult> MarkReadInApp(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var msg = await _context.NotificationMessages.FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == id);
        if (msg == null) return NotFound();
        if (IsMemberCaller() && msg.MemberId != _tenantService.MemberId) return Forbid();

        msg.ReadInAppAtUtc ??= DateTime.UtcNow;
        await _context.SaveChangesAsync();
        return Ok(new { success = true, readInAppAtUtc = msg.ReadInAppAtUtc });
    }

    // =========================================================================
    // 4. Gym-Specific Notification Workflows
    // =========================================================================

    [HttpPost("gym/share-workout")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> PushWorkoutSplit([FromBody] PushWorkoutSplitRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var body = string.IsNullOrWhiteSpace(request.Summary)
            ? $"Today's workout at {{{{GymName}}}} is {request.WorkoutTitle}. Open GIMXSOFT to view sets, reps & rest timers."
            : $"{request.WorkoutTitle}: {request.Summary}";

        var res = await _dispatchService.SendToMemberAsync(
            _tenantService.TenantId.Value,
            request.MemberId,
            NotificationTemplateCategory.DailyWorkoutPlan,
            $"Your workout is ready, {{{{MemberName}}}}",
            body,
            deepLink: "/member/workouts",
            variables: new Dictionary<string, string> { ["WorkoutName"] = request.WorkoutTitle },
            createdByUserId: _tenantService.UserId
        );
        return Ok(res);
    }

    [HttpPost("gym/send-bmi-report")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> PushBmiReport([FromBody] PushBmiReportRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var bmiText = request.Bmi.HasValue ? $"BMI {request.Bmi.Value:F1}" : "BMI updated";
        var weightText = request.WeightKg.HasValue ? $", Weight {request.WeightKg.Value:F1} kg" : "";
        var fatText = request.BodyFatPercent.HasValue ? $", Body Fat {request.BodyFatPercent.Value:F1}%" : "";

        var res = await _dispatchService.SendToMemberAsync(
            _tenantService.TenantId.Value,
            request.MemberId,
            NotificationTemplateCategory.FitnessProgress,
            "New Fitness & Body Composition Update",
            $"Hi {{{{MemberName}}}}, your latest assessment at {{{{GymName}}}} is ready ({bmiText}{weightText}{fatText}). Tap to inspect charts.",
            deepLink: "/member/progress",
            createdByUserId: _tenantService.UserId
        );
        return Ok(res);
    }

    [HttpPost("gym/send-expiry-reminder")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> PushExpiryReminder([FromBody] PushExpiryReminderRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var plan = string.IsNullOrWhiteSpace(request.PlanName) ? "{{MembershipPlan}}" : request.PlanName;
        var res = await _dispatchService.SendToMemberAsync(
            _tenantService.TenantId.Value,
            request.MemberId,
            NotificationTemplateCategory.MembershipExpiry,
            $"Membership expires in {Math.Max(0, request.DaysRemaining)} day(s)",
            $"Hi {{{{MemberName}}}}, your {plan} plan at {{{{GymName}}}} expires on {{{{ExpiryDate}}}}. Review your renewal options in the app.",
            deepLink: "/member/membership",
            variables: new Dictionary<string, string> { ["DaysRemaining"] = request.DaysRemaining.ToString() },
            createdByUserId: _tenantService.UserId
        );
        return Ok(res);
    }

    [HttpPost("gym/share-catalog")]
    [Authorize]
    public async Task<ActionResult<NotificationSendBatchResponse>> PushGymCatalog([FromBody] PushGymCatalogRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var highlight = string.IsNullOrWhiteSpace(request.HighlightPlanName) ? "membership plans" : request.HighlightPlanName;
        var res = await _dispatchService.SendToMemberAsync(
            _tenantService.TenantId.Value,
            request.MemberId,
            NotificationTemplateCategory.MembershipRenewal,
            "Explore Plans & Upgrades at {{GymName}}",
            $"Hi {{{{MemberName}}}}, check out {highlight} and personal coaching options available inside GIMXSOFT.",
            deepLink: "/member/membership",
            createdByUserId: _tenantService.UserId
        );
        return Ok(res);
    }

    // =========================================================================
    // 5. Application-Managed Notification Templates
    // =========================================================================

    [HttpGet("templates")]
    [Authorize]
    public async Task<ActionResult<List<NotificationTemplateDto>>> GetTemplates([FromQuery] string? category = null, [FromQuery] bool activeOnly = false)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var query = _context.NotificationTemplates.Where(t => t.TenantId == tenantId);
        if (activeOnly) query = query.Where(t => t.IsActive);
        if (!string.IsNullOrWhiteSpace(category) && Enum.TryParse<NotificationTemplateCategory>(category, true, out var cat))
        {
            query = query.Where(t => t.Category == cat);
        }

        var rows = await query.OrderBy(t => t.TemplateName).ToListAsync();
        return Ok(rows.Select(MapTemplateDto).ToList());
    }

    [HttpGet("templates/{id:guid}")]
    [Authorize]
    public async Task<ActionResult<NotificationTemplateDto>> GetTemplateById(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var t = await _context.NotificationTemplates.FirstOrDefaultAsync(x => x.TenantId == _tenantService.TenantId.Value && x.Id == id);
        if (t == null) return NotFound();
        return Ok(MapTemplateDto(t));
    }

    [HttpPost("templates")]
    [Authorize]
    public async Task<ActionResult<NotificationTemplateDto>> CreateTemplate([FromBody] UpsertNotificationTemplateRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        if (!Enum.TryParse<NotificationTemplateCategory>(request.Category, true, out var category))
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Category", Detail = "Unsupported notification template category.", Status = 400 });
        }

        var validation = NotificationTemplateRenderer.Validate(request.NotificationTitle, request.NotificationBody, request.DeepLink, request.ImageUrl);
        if (!validation.IsValid)
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Template Content", Detail = validation.ErrorMessage, Status = 400 });
        }

        var normalizedCode = request.TemplateCode.Trim().ToLower().Replace(" ", "_");
        if (await _context.NotificationTemplates.AnyAsync(t => t.TenantId == tenantId && t.TemplateCode == normalizedCode))
        {
            return Conflict(new ProblemDetails { Title = "Duplicate Template Code", Detail = $"Template code '{normalizedCode}' already exists.", Status = 409 });
        }

        var creatorName = _tenantService.UserId.HasValue
            ? (await _context.Users.Where(u => u.Id == _tenantService.UserId.Value).Select(u => u.FullName).FirstOrDefaultAsync() ?? "Admin")
            : "Admin";

        var tpl = new NotificationTemplate
        {
            TenantId = tenantId,
            TemplateName = request.TemplateName.Trim(),
            TemplateCode = normalizedCode,
            Category = category,
            NotificationTitle = request.NotificationTitle.Trim(),
            NotificationBody = request.NotificationBody.Trim(),
            ImageUrl = request.ImageUrl?.Trim(),
            DeepLink = validation.SanitizedDeepLink,
            VariablesJson = JsonSerializer.Serialize(validation.DetectedVariables),
            IsActive = request.IsActive,
            CreatedByUserId = _tenantService.UserId,
            CreatedByName = creatorName,
            CreatedAt = DateTime.UtcNow
        };

        _context.NotificationTemplates.Add(tpl);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetTemplateById), new { id = tpl.Id }, MapTemplateDto(tpl));
    }

    [HttpPut("templates/{id:guid}")]
    [Authorize]
    public async Task<ActionResult<NotificationTemplateDto>> UpdateTemplate(Guid id, [FromBody] UpsertNotificationTemplateRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var tpl = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.Id == id);
        if (tpl == null) return NotFound();

        if (!Enum.TryParse<NotificationTemplateCategory>(request.Category, true, out var category))
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Category", Detail = "Unsupported notification template category.", Status = 400 });
        }

        var validation = NotificationTemplateRenderer.Validate(request.NotificationTitle, request.NotificationBody, request.DeepLink, request.ImageUrl);
        if (!validation.IsValid)
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Template Content", Detail = validation.ErrorMessage, Status = 400 });
        }

        tpl.TemplateName = request.TemplateName.Trim();
        tpl.TemplateCode = request.TemplateCode.Trim().ToLower().Replace(" ", "_");
        tpl.Category = category;
        tpl.NotificationTitle = request.NotificationTitle.Trim();
        tpl.NotificationBody = request.NotificationBody.Trim();
        tpl.ImageUrl = request.ImageUrl?.Trim();
        tpl.DeepLink = validation.SanitizedDeepLink;
        tpl.VariablesJson = JsonSerializer.Serialize(validation.DetectedVariables);
        tpl.IsActive = request.IsActive;
        tpl.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync();
        return Ok(MapTemplateDto(tpl));
    }

    [HttpDelete("templates/{id:guid}")]
    [Authorize]
    public async Task<IActionResult> DeleteTemplate(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var tpl = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == _tenantService.TenantId.Value && t.Id == id);
        if (tpl == null) return NotFound();

        _context.NotificationTemplates.Remove(tpl);
        await _context.SaveChangesAsync();
        return Ok(new { success = true });
    }

    [HttpPost("templates/{id:guid}/duplicate")]
    [Authorize]
    public async Task<ActionResult<NotificationTemplateDto>> DuplicateTemplate(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var source = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.Id == id);
        if (source == null) return NotFound();

        var copyCode = $"{source.TemplateCode}_copy_{DateTime.UtcNow:HHmmss}";
        var copy = new NotificationTemplate
        {
            TenantId = tenantId,
            TemplateName = $"{source.TemplateName} (Copy)",
            TemplateCode = copyCode,
            Category = source.Category,
            NotificationTitle = source.NotificationTitle,
            NotificationBody = source.NotificationBody,
            ImageUrl = source.ImageUrl,
            DeepLink = source.DeepLink,
            VariablesJson = source.VariablesJson,
            IsActive = false,
            CreatedByUserId = _tenantService.UserId,
            CreatedByName = source.CreatedByName,
            CreatedAt = DateTime.UtcNow
        };
        _context.NotificationTemplates.Add(copy);
        await _context.SaveChangesAsync();
        return Ok(MapTemplateDto(copy));
    }

    [HttpPost("templates/{id:guid}/preview")]
    [Authorize]
    public async Task<ActionResult<PreviewTemplateResponse>> PreviewTemplate(Guid id, [FromBody] PreviewTemplateRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var tpl = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.Id == id);
        if (tpl == null) return NotFound();

        Dictionary<string, string> vars = new(StringComparer.OrdinalIgnoreCase)
        {
            ["MemberName"] = "Marcus Vance",
            ["GymName"] = "Titan Fitness Club",
            ["WorkoutName"] = "Upper Body Power Split",
            ["TrainerName"] = "Coach Elena",
            ["MembershipPlan"] = "Annual Elite",
            ["ExpiryDate"] = DateTime.UtcNow.AddDays(5).ToString("dd MMM yyyy"),
            ["Amount"] = "₹2,499",
            ["DaysRemaining"] = "5"
        };

        if (request.MemberId.HasValue)
        {
            var member = await _context.Members.FirstOrDefaultAsync(m => m.TenantId == tenantId && m.Id == request.MemberId.Value);
            if (member != null)
            {
                vars = await _dispatchService.BuildMemberVariablesAsync(tenantId, member, request.CustomVariables);
            }
        }
        else if (request.CustomVariables != null)
        {
            foreach (var kv in request.CustomVariables)
            {
                vars[kv.Key] = kv.Value;
            }
        }

        var validation = NotificationTemplateRenderer.Validate(tpl.NotificationTitle, tpl.NotificationBody, tpl.DeepLink, tpl.ImageUrl);
        return Ok(new PreviewTemplateResponse(
            NotificationTemplateRenderer.RenderText(tpl.NotificationTitle, vars),
            NotificationTemplateRenderer.RenderText(tpl.NotificationBody, vars),
            validation.SanitizedDeepLink,
            validation.DetectedVariables,
            validation.UnsupportedVariables
        ));
    }

    // =========================================================================
    // 6. Broadcast Campaigns & Audience Segmentation
    // =========================================================================

    [HttpGet("campaigns/preview-audience")]
    [Authorize]
    public async Task<ActionResult<NotificationAudiencePreviewDto>> PreviewAudience(
        [FromQuery] string segment = "AllActiveMembers",
        [FromQuery] Guid? branchId = null,
        [FromQuery] Guid? specificPlanId = null)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        if (!Enum.TryParse<NotificationAudienceSegment>(segment, true, out var parsedSegment))
        {
            parsedSegment = NotificationAudienceSegment.AllActiveMembers;
        }

        var preview = await _dispatchService.PreviewAudienceAsync(
            _tenantService.TenantId.Value,
            parsedSegment,
            branchId,
            specificPlanId
        );
        return Ok(preview);
    }

    [HttpGet("campaigns")]
    [Authorize]
    public async Task<ActionResult<List<NotificationCampaignDto>>> GetCampaigns()
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var list = await _context.NotificationCampaigns
            .Where(c => c.TenantId == _tenantService.TenantId.Value)
            .OrderByDescending(c => c.CreatedAtUtc)
            .ToListAsync();

        return Ok(list.Select(MapCampaignDto).ToList());
    }

    [HttpGet("campaigns/{id:guid}")]
    [Authorize]
    public async Task<ActionResult<object>> GetCampaignDetails(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var campaign = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == tenantId && c.Id == id);
        if (campaign == null) return NotFound();

        var recipients = await _context.NotificationCampaignRecipients
            .Where(r => r.TenantId == tenantId && r.CampaignId == id)
            .OrderBy(r => r.MemberName)
            .Select(r => new NotificationCampaignRecipientDto(
                r.Id, r.MemberId, r.MemberName, r.MemberDeviceId,
                r.Platform.HasValue ? r.Platform.Value.ToString() : null,
                r.Status.ToString(), r.FcmMessageId, r.AttemptCount,
                r.LastAttemptAtUtc, r.FailureReason, r.ErrorCode
            ))
            .ToListAsync();

        return Ok(new { campaign = MapCampaignDto(campaign), recipients });
    }

    [HttpPost("campaigns")]
    [Authorize]
    public async Task<ActionResult<NotificationCampaignDto>> CreateCampaign([FromBody] CreateNotificationCampaignRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var idempKey = request.IdempotencyKey ?? Request?.Headers["Idempotency-Key"].FirstOrDefault();
        if (!string.IsNullOrWhiteSpace(idempKey))
        {
            var existing = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == tenantId && c.IdempotencyKey == idempKey);
            if (existing != null) return Ok(MapCampaignDto(existing));
        }

        NotificationTemplate? template = null;
        if (request.TemplateId.HasValue)
        {
            template = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.Id == request.TemplateId.Value);
        }
        else if (!string.IsNullOrWhiteSpace(request.TemplateCode))
        {
            template = await _context.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenantId && t.TemplateCode == request.TemplateCode.Trim());
        }

        var title = !string.IsNullOrWhiteSpace(request.Title) ? request.Title : (template?.NotificationTitle ?? string.Empty);
        var body = !string.IsNullOrWhiteSpace(request.Body) ? request.Body : (template?.NotificationBody ?? string.Empty);
        var deepLink = !string.IsNullOrWhiteSpace(request.DeepLink) ? request.DeepLink : template?.DeepLink;
        var imageUrl = !string.IsNullOrWhiteSpace(request.ImageUrl) ? request.ImageUrl : template?.ImageUrl;

        var validation = NotificationTemplateRenderer.Validate(title, body, deepLink, imageUrl);
        if (!validation.IsValid)
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Campaign Notification", Detail = validation.ErrorMessage, Status = 400 });
        }

        if (!Enum.TryParse<NotificationAudienceSegment>(request.AudienceSegment, true, out var segment))
        {
            segment = NotificationAudienceSegment.AllActiveMembers;
        }

        var isFuture = request.ScheduledAtUtc.HasValue && request.ScheduledAtUtc.Value > DateTime.UtcNow.AddSeconds(15);

        var campaign = new NotificationCampaign
        {
            TenantId = tenantId,
            BranchId = request.BranchId,
            Name = request.Name.Trim(),
            Description = request.Description?.Trim(),
            AudienceSegment = segment,
            SpecificPlanId = request.SpecificPlanId,
            CustomMemberIdsJson = request.CustomMemberIds != null ? JsonSerializer.Serialize(request.CustomMemberIds) : null,
            TemplateId = template?.Id,
            TemplateCode = template?.TemplateCode ?? request.TemplateCode,
            Title = title.Trim(),
            Body = body.Trim(),
            ImageUrl = imageUrl?.Trim(),
            DeepLink = validation.SanitizedDeepLink ?? "/member/notifications",
            Status = isFuture ? NotificationCampaignStatus.Scheduled : NotificationCampaignStatus.Draft,
            IdempotencyKey = idempKey,
            ScheduledAtUtc = request.ScheduledAtUtc?.ToUniversalTime(),
            CreatedByUserId = _tenantService.UserId,
            CreatedAtUtc = DateTime.UtcNow
        };

        _context.NotificationCampaigns.Add(campaign);
        await _context.SaveChangesAsync();

        if (!isFuture)
        {
            await _dispatchService.ExecuteCampaignAsync(tenantId, campaign.Id);
            await _context.Entry(campaign).ReloadAsync();
        }

        return CreatedAtAction(nameof(GetCampaignDetails), new { id = campaign.Id }, MapCampaignDto(campaign));
    }

    [HttpPost("campaigns/{id:guid}/schedule")]
    [Authorize]
    public async Task<ActionResult<NotificationCampaignDto>> ScheduleCampaign(Guid id, [FromBody] ScheduleCampaignRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var campaign = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == _tenantService.TenantId.Value && c.Id == id);
        if (campaign == null) return NotFound();
        if (campaign.Status is NotificationCampaignStatus.Completed or NotificationCampaignStatus.Cancelled)
        {
            return BadRequest(new { message = $"Cannot schedule campaign in {campaign.Status} state." });
        }

        campaign.ScheduledAtUtc = request.ScheduledAtUtc.ToUniversalTime();
        campaign.Status = NotificationCampaignStatus.Scheduled;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();

        return Ok(MapCampaignDto(campaign));
    }

    [HttpPost("campaigns/{id:guid}/pause")]
    [Authorize]
    public async Task<ActionResult<NotificationCampaignDto>> PauseCampaign(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var campaign = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == _tenantService.TenantId.Value && c.Id == id);
        if (campaign == null) return NotFound();

        campaign.Status = NotificationCampaignStatus.Paused;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();
        return Ok(MapCampaignDto(campaign));
    }

    [HttpPost("campaigns/{id:guid}/resume")]
    [Authorize]
    public async Task<ActionResult<NotificationCampaignDto>> ResumeCampaign(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var campaign = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == _tenantService.TenantId.Value && c.Id == id);
        if (campaign == null) return NotFound();

        campaign.Status = NotificationCampaignStatus.Processing;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();

        await _dispatchService.ExecuteCampaignAsync(_tenantService.TenantId.Value, id, retryEligibleOnly: true);
        await _context.Entry(campaign).ReloadAsync();
        return Ok(MapCampaignDto(campaign));
    }

    [HttpPost("campaigns/{id:guid}/cancel")]
    [Authorize]
    public async Task<ActionResult<NotificationCampaignDto>> CancelCampaign(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var campaign = await _context.NotificationCampaigns.FirstOrDefaultAsync(c => c.TenantId == _tenantService.TenantId.Value && c.Id == id);
        if (campaign == null) return NotFound();

        campaign.Status = NotificationCampaignStatus.Cancelled;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();
        return Ok(MapCampaignDto(campaign));
    }

    // =========================================================================
    // 7. Automation Rules
    // =========================================================================

    [HttpGet("automation-rules")]
    [Authorize]
    public async Task<ActionResult<List<NotificationAutomationRuleDto>>> GetAutomationRules()
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var rules = await _context.NotificationAutomationRules
            .Where(r => r.TenantId == _tenantService.TenantId.Value)
            .OrderBy(r => r.WorkflowType)
            .ToListAsync();

        return Ok(rules.Select(MapRuleDto).ToList());
    }

    [HttpPost("automation-rules")]
    [Authorize]
    public async Task<ActionResult<NotificationAutomationRuleDto>> CreateAutomationRule([FromBody] UpsertAutomationRuleRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        if (!Enum.TryParse<NotificationAutomationWorkflow>(request.WorkflowType, true, out var workflow))
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Workflow Type", Detail = "Unsupported automation workflow type.", Status = 400 });
        }

        var rule = new NotificationAutomationRule
        {
            TenantId = tenantId,
            BranchId = request.BranchId,
            Name = request.Name.Trim(),
            WorkflowType = workflow,
            TemplateId = request.TemplateId,
            TemplateCode = request.TemplateCode?.Trim(),
            IsEnabled = request.IsEnabled,
            ScheduleExpression = request.ScheduleExpression.Trim(),
            TriggerDaysBefore = request.TriggerDaysBefore,
            InactivityThresholdDays = request.InactivityThresholdDays,
            MinutesBeforeSession = request.MinutesBeforeSession,
            TimeZoneId = string.IsNullOrWhiteSpace(request.TimeZoneId) ? "Asia/Kolkata" : request.TimeZoneId.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
        _context.NotificationAutomationRules.Add(rule);
        await _context.SaveChangesAsync();
        return Ok(MapRuleDto(rule));
    }

    [HttpPut("automation-rules/{id:guid}")]
    [Authorize]
    public async Task<ActionResult<NotificationAutomationRuleDto>> UpdateAutomationRule(Guid id, [FromBody] UpsertAutomationRuleRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var rule = await _context.NotificationAutomationRules.FirstOrDefaultAsync(r => r.TenantId == _tenantService.TenantId.Value && r.Id == id);
        if (rule == null) return NotFound();

        if (!Enum.TryParse<NotificationAutomationWorkflow>(request.WorkflowType, true, out var workflow))
        {
            return BadRequest(new ProblemDetails { Title = "Invalid Workflow Type", Detail = "Unsupported automation workflow type.", Status = 400 });
        }

        rule.Name = request.Name.Trim();
        rule.WorkflowType = workflow;
        rule.BranchId = request.BranchId;
        rule.TemplateId = request.TemplateId;
        rule.TemplateCode = request.TemplateCode?.Trim();
        rule.IsEnabled = request.IsEnabled;
        rule.ScheduleExpression = request.ScheduleExpression.Trim();
        rule.TriggerDaysBefore = request.TriggerDaysBefore;
        rule.InactivityThresholdDays = request.InactivityThresholdDays;
        rule.MinutesBeforeSession = request.MinutesBeforeSession;
        rule.TimeZoneId = string.IsNullOrWhiteSpace(request.TimeZoneId) ? "Asia/Kolkata" : request.TimeZoneId.Trim();
        rule.UpdatedAtUtc = DateTime.UtcNow;

        await _context.SaveChangesAsync();
        return Ok(MapRuleDto(rule));
    }

    [HttpDelete("automation-rules/{id:guid}")]
    [Authorize]
    public async Task<IActionResult> DeleteAutomationRule(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var rule = await _context.NotificationAutomationRules.FirstOrDefaultAsync(r => r.TenantId == _tenantService.TenantId.Value && r.Id == id);
        if (rule == null) return NotFound();

        _context.NotificationAutomationRules.Remove(rule);
        await _context.SaveChangesAsync();
        return Ok(new { success = true });
    }

    [HttpPost("automation-rules/{id:guid}/toggle")]
    [Authorize]
    public async Task<ActionResult<NotificationAutomationRuleDto>> ToggleAutomationRule(Guid id, [FromBody] ToggleAutomationRuleRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();

        var rule = await _context.NotificationAutomationRules.FirstOrDefaultAsync(r => r.TenantId == _tenantService.TenantId.Value && r.Id == id);
        if (rule == null) return NotFound();

        rule.IsEnabled = request.IsEnabled;
        rule.UpdatedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();
        return Ok(MapRuleDto(rule));
    }

    [HttpGet("automation-rules/{id:guid}/executions")]
    [Authorize]
    public async Task<ActionResult<List<NotificationMessageDto>>> GetAutomationRuleExecutions(Guid id)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var rows = await _context.NotificationMessages
            .Include(m => m.Member)
            .Include(m => m.MemberDevice)
            .Where(m => m.TenantId == tenantId && m.TriggeredByRuleId == id)
            .OrderByDescending(m => m.CreatedAtUtc)
            .Take(100)
            .ToListAsync();

        return Ok(rows.Select(r => NotificationDispatchService.ToDto(
            r,
            r.Member != null ? $"{r.Member.FirstName} {r.Member.LastName}".Trim() : "Member",
            r.MemberDevice?.Platform.ToString()
        )).ToList());
    }

    // =========================================================================
    // 8. Preferences, Consent & Suppression
    // =========================================================================

    [HttpGet("preferences")]
    [Authorize]
    public async Task<ActionResult<NotificationPreferenceDto>> GetMyPreferences([FromQuery] Guid? memberId = null)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var targetMemberId = IsMemberCaller() ? _tenantService.MemberId : memberId;
        if (!targetMemberId.HasValue) return BadRequest(new { message = "MemberId is required." });

        var dto = await BuildPreferenceDtoAsync(tenantId, targetMemberId.Value);
        return Ok(dto);
    }

    [HttpPut("preferences")]
    [Authorize]
    public async Task<ActionResult<NotificationPreferenceDto>> UpdateMyPreferences(
        [FromBody] UpdateNotificationPreferenceRequest request,
        [FromQuery] Guid? memberId = null)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var targetMemberId = IsMemberCaller() ? _tenantService.MemberId : (memberId ?? _tenantService.MemberId);
        if (!targetMemberId.HasValue) return BadRequest(new { message = "MemberId is required." });

        var pref = await _context.NotificationPreferences.FirstOrDefaultAsync(p => p.TenantId == tenantId && p.MemberId == targetMemberId.Value);
        if (pref == null)
        {
            pref = new NotificationPreference { TenantId = tenantId, MemberId = targetMemberId.Value };
            _context.NotificationPreferences.Add(pref);
        }

        pref.PushEnabled = request.PushEnabled;
        pref.WorkoutRemindersEnabled = request.WorkoutRemindersEnabled;
        pref.MembershipAlertsEnabled = request.MembershipAlertsEnabled;
        pref.PaymentReceiptsEnabled = request.PaymentReceiptsEnabled;
        pref.PromotionalCampaignsEnabled = request.PromotionalCampaignsEnabled;
        pref.FitnessProgressEnabled = request.FitnessProgressEnabled;
        pref.TrainerUpdatesEnabled = request.TrainerUpdatesEnabled;
        pref.QuietHoursStart = request.QuietHoursStart;
        pref.QuietHoursEnd = request.QuietHoursEnd;
        pref.UpdatedAtUtc = DateTime.UtcNow;

        await _context.SaveChangesAsync();
        return Ok(await BuildPreferenceDtoAsync(tenantId, targetMemberId.Value));
    }

    [HttpPost("consent")]
    [Authorize]
    public async Task<IActionResult> RecordConsent([FromBody] RecordNotificationConsentRequest request)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        var tenantId = _tenantService.TenantId.Value;

        var targetMemberId = IsMemberCaller() ? _tenantService.MemberId : (request.MemberId ?? _tenantService.MemberId);
        if (!targetMemberId.HasValue) return BadRequest(new { message = "MemberId is required." });

        var consent = await _context.NotificationConsents.FirstOrDefaultAsync(c => c.TenantId == tenantId && c.MemberId == targetMemberId.Value);
        var now = DateTime.UtcNow;
        if (consent == null)
        {
            consent = new NotificationConsent { TenantId = tenantId, MemberId = targetMemberId.Value };
            _context.NotificationConsents.Add(consent);
        }

        consent.HasConsented = request.HasConsented;
        consent.ConsentSource = request.ConsentSource;
        consent.UpdatedAtUtc = now;
        if (request.HasConsented)
        {
            consent.ConsentedAtUtc = now;
            consent.RevokedAtUtc = null;
        }
        else
        {
            consent.RevokedAtUtc = now;
        }

        if (request.AllowedCategories != null)
        {
            consent.AllowedCategoriesJson = JsonSerializer.Serialize(request.AllowedCategories);
        }

        // Lift suppression if user re-consents, or record suppression if revoking
        var activeSuppression = await _context.NotificationSuppressions
            .FirstOrDefaultAsync(s => s.TenantId == tenantId && s.MemberId == targetMemberId.Value && s.IsActive);

        if (!request.HasConsented && activeSuppression == null)
        {
            _context.NotificationSuppressions.Add(new NotificationSuppression
            {
                TenantId = tenantId,
                MemberId = targetMemberId.Value,
                Reason = $"Revoked via {request.ConsentSource}",
                SuppressedByUserId = _tenantService.UserId,
                IsActive = true,
                SuppressedAtUtc = now
            });
        }
        else if (request.HasConsented && activeSuppression != null)
        {
            activeSuppression.IsActive = false;
            activeSuppression.LiftedAtUtc = now;
        }

        await _context.SaveChangesAsync();
        return Ok(new { success = true, hasConsented = consent.HasConsented, memberId = targetMemberId.Value });
    }

    // =========================================================================
    // 9. Analytics (Real DB Metrics Only — Zero Fabricated Delivery Receipts)
    // =========================================================================

    [HttpGet("analytics/overview")]
    [Authorize]
    public async Task<ActionResult<NotificationOverviewAnalyticsDto>> GetOverviewAnalytics()
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        var msgs = await _context.NotificationMessages.Where(m => m.TenantId == tenantId).ToListAsync();
        var devices = await _context.MemberDevices.Where(d => d.TenantId == tenantId && d.IsActive && d.NotificationPermissionGranted).ToListAsync();

        var activeCampaigns = await _context.NotificationCampaigns.CountAsync(c =>
            c.TenantId == tenantId &&
            (c.Status == NotificationCampaignStatus.Scheduled || c.Status == NotificationCampaignStatus.Processing));

        var scheduledMsgs = msgs.Count(m => m.Status == NotificationDeliveryStatus.Queued);
        var disabledPrefs = await _context.NotificationPreferences.CountAsync(p => p.TenantId == tenantId && !p.PushEnabled);

        var accepted = msgs.Count(m => m.Status == NotificationDeliveryStatus.AcceptedByFCM);
        var failed = msgs.Count(m => m.Status == NotificationDeliveryStatus.Failed);
        var queued = msgs.Count(m => m.Status == NotificationDeliveryStatus.Queued);
        var retryScheduled = msgs.Count(m => m.Status == NotificationDeliveryStatus.RetryScheduled);
        var invalidToken = msgs.Count(m => m.Status == NotificationDeliveryStatus.InvalidToken);
        var cancelled = msgs.Count(m => m.Status == NotificationDeliveryStatus.Cancelled);

        var attempted = accepted + failed + invalidToken;
        var acceptanceRate = attempted > 0 ? Math.Round(accepted * 100.0 / attempted, 1) : 0.0;

        var breakdown = msgs
            .GroupBy(m => m.Category.ToString())
            .ToDictionary(g => g.Key, g => g.Count());

        return Ok(new NotificationOverviewAnalyticsDto(
            TotalNotificationsSent: msgs.Count,
            AcceptedByFcmCount: accepted,
            FailedCount: failed,
            QueuedCount: queued,
            RetryScheduledCount: retryScheduled,
            InvalidTokenCount: invalidToken,
            CancelledCount: cancelled,
            ActiveRegisteredDevices: devices.Count,
            AndroidDevices: devices.Count(d => d.Platform == DevicePlatform.Android),
            IosDevices: devices.Count(d => d.Platform == DevicePlatform.iOS),
            WebDevices: devices.Count(d => d.Platform == DevicePlatform.Web),
            ActiveCampaigns: activeCampaigns,
            ScheduledNotifications: scheduledMsgs,
            DisabledPreferencesCount: disabledPrefs,
            FcmAcceptanceRatePercentage: acceptanceRate,
            CategoryBreakdown: breakdown
        ));
    }

    [HttpGet("analytics/daily-trends")]
    [Authorize]
    public async Task<ActionResult<List<NotificationDailyTrendDto>>> GetDailyTrends([FromQuery] int days = 7)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        days = Math.Clamp(days, 1, 90);
        var startDate = DateTime.UtcNow.Date.AddDays(-(days - 1));

        var msgs = await _context.NotificationMessages
            .Where(m => m.TenantId == tenantId && m.CreatedAtUtc >= startDate)
            .ToListAsync();

        var trends = Enumerable.Range(0, days).Select(offset =>
        {
            var day = startDate.AddDays(offset);
            var dayMsgs = msgs.Where(m => m.CreatedAtUtc.Date == day).ToList();
            return new NotificationDailyTrendDto(
                day.ToString("MMM dd"),
                dayMsgs.Count(m => m.Status == NotificationDeliveryStatus.AcceptedByFCM),
                dayMsgs.Count(m => m.Status == NotificationDeliveryStatus.Failed),
                dayMsgs.Count(m => m.Status == NotificationDeliveryStatus.InvalidToken),
                dayMsgs.Count(m => m.Status == NotificationDeliveryStatus.Queued || m.Status == NotificationDeliveryStatus.RetryScheduled)
            );
        }).ToList();

        return Ok(trends);
    }

    [HttpGet("analytics/failures")]
    [Authorize]
    public async Task<ActionResult<List<NotificationFailureDiagnosticDto>>> GetFailureDiagnostics([FromQuery] int limit = 50)
    {
        if (!_tenantService.TenantId.HasValue) return Unauthorized();
        if (IsMemberCaller()) return Forbid();
        var tenantId = _tenantService.TenantId.Value;

        limit = Math.Clamp(limit, 1, 200);
        var failedRows = await _context.NotificationMessages
            .Include(m => m.Member)
            .Where(m => m.TenantId == tenantId &&
                        (m.Status == NotificationDeliveryStatus.Failed ||
                         m.Status == NotificationDeliveryStatus.InvalidToken ||
                         m.Status == NotificationDeliveryStatus.RetryScheduled))
            .OrderByDescending(m => m.CreatedAtUtc)
            .Take(limit)
            .ToListAsync();

        return Ok(failedRows.Select(r => new NotificationFailureDiagnosticDto(
            r.Id,
            r.MemberId,
            r.Member != null ? $"{r.Member.FirstName} {r.Member.LastName}".Trim() : "Member",
            r.Category.ToString(),
            r.Status.ToString(),
            r.ErrorCode,
            r.FailureReason,
            r.RetryCount,
            r.CreatedAtUtc
        )).ToList());
    }

    // =========================================================================
    // Mapping & Helpers
    // =========================================================================

    private async Task EnsureMemberConsentAndPrefAsync(Guid tenantId, Guid memberId, bool permissionGranted)
    {
        var prefExists = await _context.NotificationPreferences.AnyAsync(p => p.TenantId == tenantId && p.MemberId == memberId);
        if (!prefExists)
        {
            _context.NotificationPreferences.Add(new NotificationPreference
            {
                TenantId = tenantId,
                MemberId = memberId,
                PushEnabled = permissionGranted
            });
        }

        var consentExists = await _context.NotificationConsents.AnyAsync(c => c.TenantId == tenantId && c.MemberId == memberId);
        if (!consentExists)
        {
            _context.NotificationConsents.Add(new NotificationConsent
            {
                TenantId = tenantId,
                MemberId = memberId,
                HasConsented = permissionGranted,
                ConsentSource = "Member Device Registration"
            });
        }
    }

    private async Task<NotificationPreferenceDto> BuildPreferenceDtoAsync(Guid tenantId, Guid memberId)
    {
        var pref = await _context.NotificationPreferences.FirstOrDefaultAsync(p => p.TenantId == tenantId && p.MemberId == memberId);
        var consent = await _context.NotificationConsents.FirstOrDefaultAsync(c => c.TenantId == tenantId && c.MemberId == memberId);
        var suppressed = await _context.NotificationSuppressions.AnyAsync(s => s.TenantId == tenantId && s.MemberId == memberId && s.IsActive);

        return new NotificationPreferenceDto(
            memberId,
            pref?.PushEnabled ?? true,
            pref?.WorkoutRemindersEnabled ?? true,
            pref?.MembershipAlertsEnabled ?? true,
            pref?.PaymentReceiptsEnabled ?? true,
            pref?.PromotionalCampaignsEnabled ?? true,
            pref?.FitnessProgressEnabled ?? true,
            pref?.TrainerUpdatesEnabled ?? true,
            pref?.QuietHoursStart,
            pref?.QuietHoursEnd,
            consent?.HasConsented ?? true,
            suppressed,
            pref?.UpdatedAtUtc ?? DateTime.UtcNow
        );
    }

    private FirebaseIntegrationDto MapIntegrationDto(FirebaseIntegration integration) => new(
        integration.Id,
        integration.TenantId,
        ResolveEffectiveValue(integration.ProjectId, _configuration["Firebase:ProjectId"]),
        ResolveEffectiveValue(integration.WebVapidKey, _configuration["Firebase:WebVapidKey"]),
        ResolveEffectiveValue(integration.WebApiKey, _configuration["Firebase:WebApiKey"]),
        ResolveEffectiveValue(integration.WebAppId, _configuration["Firebase:WebAppId"]),
        ResolveEffectiveValue(integration.MessagingSenderId, _configuration["Firebase:MessagingSenderId"]),
        ResolveEffectiveValue(integration.AuthDomain, _configuration["Firebase:AuthDomain"]),
        ResolveEffectiveValue(integration.StorageBucket, _configuration["Firebase:StorageBucket"]),
        integration.AndroidConfigured,
        integration.IosConfigured,
        integration.WebPushConfigured,
        integration.DefaultTimeZoneId,
        integration.IsEnabled,
        _fcmSender.IsConfigured,
        _fcmSender.IsConfigured ? "READY" : "AWAITING_CREDENTIALS",
        integration.LegacyWhatsAppMessagesArchived,
        integration.LastSyncedAtUtc
    );

    private static MemberDeviceDto MapDeviceDto(MemberDevice d, string memberName) => new(
        d.Id,
        d.TenantId,
        d.BranchId,
        d.MemberId,
        memberName,
        FirebaseAdminFcmSender.MaskToken(d.FcmToken),
        d.Platform.ToString(),
        d.DeviceIdentifier,
        d.DeviceLabel,
        d.AppVersion,
        d.IsActive,
        d.NotificationPermissionGranted,
        d.LastTokenRefreshAt,
        d.LastSeenAt,
        d.InvalidatedAt,
        d.InvalidationReason,
        d.CreatedAt
    );

    private static NotificationTemplateDto MapTemplateDto(NotificationTemplate t)
    {
        var vars = new List<string>();
        try { vars = JsonSerializer.Deserialize<List<string>>(t.VariablesJson) ?? new(); } catch { }
        return new NotificationTemplateDto(
            t.Id,
            t.TemplateName,
            t.TemplateCode,
            t.Category.ToString(),
            t.NotificationTitle,
            t.NotificationBody,
            t.ImageUrl,
            t.DeepLink,
            vars,
            t.IsActive,
            t.CreatedByName,
            t.CreatedAt,
            t.UpdatedAt
        );
    }

    private static NotificationCampaignDto MapCampaignDto(NotificationCampaign c) => new(
        c.Id,
        c.Name,
        c.Description,
        c.AudienceSegment.ToString(),
        c.BranchId,
        c.SpecificPlanId,
        c.TemplateCode,
        c.Title,
        c.Body,
        c.ImageUrl,
        c.DeepLink,
        c.Status.ToString(),
        c.ScheduledAtUtc,
        c.StartedAtUtc,
        c.CompletedAtUtc,
        c.TotalRecipients,
        c.TargetedDevicesCount,
        c.QueuedCount,
        c.AcceptedByFcmCount,
        c.FailedCount,
        c.InvalidTokenCount,
        c.RetryScheduledCount,
        c.SuppressedCount,
        c.CreatedAtUtc
    );

    private static NotificationAutomationRuleDto MapRuleDto(NotificationAutomationRule r) => new(
        r.Id,
        r.BranchId,
        r.Name,
        r.WorkflowType.ToString(),
        r.TemplateId,
        r.TemplateCode,
        r.IsEnabled,
        r.ScheduleExpression,
        r.TriggerDaysBefore,
        r.InactivityThresholdDays,
        r.MinutesBeforeSession,
        r.TimeZoneId,
        r.LastExecutedAtUtc,
        r.TotalExecutions,
        r.AcceptedDispatches,
        r.FailedDispatches
    );
}
