using System.ComponentModel.DataAnnotations;
using GimXSoft.Api.Entities;

namespace GimXSoft.Api.DTOs;

// =========================================================================
// 1. Firebase Client & Tenant Integration Configuration
// =========================================================================
public record FirebaseClientConfigDto(
    bool IsConfigured,
    string ProjectId,
    string WebVapidKey,
    string ApiKey,
    string AppId,
    string MessagingSenderId,
    string AuthDomain,
    string StorageBucket
);

public record FirebaseIntegrationDto(
    Guid Id,
    Guid TenantId,
    string ProjectId,
    string WebVapidKey,
    string ApiKey,
    string AppId,
    string MessagingSenderId,
    string AuthDomain,
    string StorageBucket,
    bool AndroidConfigured,
    bool IosConfigured,
    bool WebPushConfigured,
    string DefaultTimeZoneId,
    bool IsEnabled,
    bool BackendCredentialsConfigured,
    string HealthStatus,
    int LegacyWhatsAppMessagesArchived,
    DateTime? LastSyncedAtUtc
);

public record UpdateFirebaseIntegrationRequest(
    string? ProjectId,
    string? WebVapidKey,
    string? WebApiKey,
    string? WebAppId,
    string? MessagingSenderId,
    string? AuthDomain,
    string? StorageBucket,
    bool? AndroidConfigured,
    bool? IosConfigured,
    bool? WebPushConfigured,
    string? DefaultTimeZoneId,
    bool? IsEnabled
);

// =========================================================================
// 2. Member Device Registration & Management (Tokens ALWAYS masked in responses)
// =========================================================================
public record RegisterDeviceRequest(
    [Required] string FcmToken,
    [Required] string Platform, // Android, iOS, Web
    [Required] string DeviceIdentifier,
    string? DeviceLabel = null,
    string? AppVersion = null,
    bool NotificationPermissionGranted = true,
    Guid? MemberId = null // Ignored for Role=Member (derived strictly from JWT claims); used only when Staff registers on behalf of tenant member
);

public record RefreshDeviceTokenRequest(
    [Required] string DeviceIdentifier,
    [Required] string NewFcmToken,
    string? OldFcmToken = null,
    bool? NotificationPermissionGranted = null
);

public record MemberDeviceDto(
    Guid Id,
    Guid TenantId,
    Guid? BranchId,
    Guid MemberId,
    string MemberName,
    string MaskedToken,
    string Platform,
    string DeviceIdentifier,
    string? DeviceLabel,
    string? AppVersion,
    bool IsActive,
    bool NotificationPermissionGranted,
    DateTime LastTokenRefreshAt,
    DateTime LastSeenAt,
    DateTime? InvalidatedAt,
    string? InvalidationReason,
    DateTime CreatedAt
);

// =========================================================================
// 3. Individual Notifications & History
// =========================================================================
public record SendNotificationRequest(
    [Required] Guid MemberId,
    Guid? TemplateId = null,
    string? TemplateCode = null,
    string? Category = null,
    string? Title = null,
    string? Body = null,
    string? ImageUrl = null,
    string? DeepLink = null,
    Dictionary<string, string>? Variables = null,
    string? IdempotencyKey = null,
    DateTime? ScheduledForUtc = null
);

public record SendTestNotificationRequest(
    Guid? MemberId = null,
    Guid? DeviceId = null,
    string? Title = null,
    string? Body = null,
    string? DeepLink = null
);

public record NotificationMessageDto(
    Guid Id,
    Guid TenantId,
    Guid? BranchId,
    Guid MemberId,
    string MemberName,
    Guid? MemberDeviceId,
    string? DevicePlatform,
    string? TemplateCode,
    string Category,
    string Title,
    string Body,
    string? ImageUrl,
    string? DeepLink,
    string Status,
    string? FcmMessageId,
    string? FailureReason,
    string? ErrorCode,
    int RetryCount,
    bool IsTest,
    DateTime? SentAtUtc,
    DateTime? AcceptedAtUtc,
    DateTime? ReadInAppAtUtc,
    DateTime CreatedAtUtc
);

public record NotificationSendBatchResponse(
    bool Success,
    int DispatchedDeviceCount,
    int AcceptedByFcmCount,
    int FailedCount,
    int InvalidTokenCount,
    string Status,
    string? Message,
    List<NotificationMessageDto> Records
);

// =========================================================================
// 4. Templates
// =========================================================================
public record NotificationTemplateDto(
    Guid Id,
    string TemplateName,
    string TemplateCode,
    string Category,
    string NotificationTitle,
    string NotificationBody,
    string? ImageUrl,
    string? DeepLink,
    List<string> Variables,
    bool IsActive,
    string CreatedByName,
    DateTime CreatedAt,
    DateTime? UpdatedAt
);

public record UpsertNotificationTemplateRequest(
    [Required] string TemplateName,
    [Required] string TemplateCode,
    [Required] string Category,
    [Required] string NotificationTitle,
    [Required] string NotificationBody,
    string? ImageUrl = null,
    string? DeepLink = null,
    bool IsActive = true
);

public record PreviewTemplateRequest(
    Guid? MemberId = null,
    Dictionary<string, string>? CustomVariables = null
);

public record PreviewTemplateResponse(
    string RenderedTitle,
    string RenderedBody,
    string? SafeDeepLink,
    List<string> DetectedVariables,
    List<string> UnsupportedVariables
);

// =========================================================================
// 5. Broadcast Campaigns & Audience Segmentation
// =========================================================================
public record CreateNotificationCampaignRequest(
    [Required] string Name,
    string? Description = null,
    [Required] string AudienceSegment = "AllActiveMembers",
    Guid? BranchId = null,
    Guid? SpecificPlanId = null,
    List<Guid>? CustomMemberIds = null,
    Guid? TemplateId = null,
    string? TemplateCode = null,
    [Required] string Title = "",
    [Required] string Body = "",
    string? ImageUrl = null,
    string? DeepLink = null,
    DateTime? ScheduledAtUtc = null,
    string? IdempotencyKey = null
);

public record ScheduleCampaignRequest(DateTime ScheduledAtUtc);

public record NotificationCampaignDto(
    Guid Id,
    string Name,
    string? Description,
    string AudienceSegment,
    Guid? BranchId,
    Guid? SpecificPlanId,
    string? TemplateCode,
    string Title,
    string Body,
    string? ImageUrl,
    string? DeepLink,
    string Status,
    DateTime? ScheduledAtUtc,
    DateTime? StartedAtUtc,
    DateTime? CompletedAtUtc,
    int TotalRecipients,
    int TargetedDevicesCount,
    int QueuedCount,
    int AcceptedByFcmCount,
    int FailedCount,
    int InvalidTokenCount,
    int RetryScheduledCount,
    int SuppressedCount,
    DateTime CreatedAtUtc
);

public record NotificationCampaignRecipientDto(
    Guid Id,
    Guid MemberId,
    string MemberName,
    Guid? MemberDeviceId,
    string? Platform,
    string Status,
    string? FcmMessageId,
    int AttemptCount,
    DateTime? LastAttemptAtUtc,
    string? FailureReason,
    string? ErrorCode
);

public record NotificationAudienceMemberPreviewDto(
    Guid MemberId,
    string MemberName,
    string Email,
    int ActiveDevicesCount,
    bool HasConsent,
    bool PushEnabled
);

public record NotificationAudiencePreviewDto(
    string Segment,
    int MatchedMembersCount,
    int EligibleDevicesCount,
    int ExcludedOptOutOrNoDeviceCount,
    List<NotificationAudienceMemberPreviewDto> SampleMembers
);

// =========================================================================
// 6. Automation Rules
// =========================================================================
public record NotificationAutomationRuleDto(
    Guid Id,
    Guid? BranchId,
    string Name,
    string WorkflowType,
    Guid? TemplateId,
    string? TemplateCode,
    bool IsEnabled,
    string ScheduleExpression,
    int? TriggerDaysBefore,
    int? InactivityThresholdDays,
    int? MinutesBeforeSession,
    string TimeZoneId,
    DateTime? LastExecutedAtUtc,
    int TotalExecutions,
    int AcceptedDispatches,
    int FailedDispatches
);

public record UpsertAutomationRuleRequest(
    [Required] string Name,
    [Required] string WorkflowType,
    Guid? BranchId = null,
    Guid? TemplateId = null,
    string? TemplateCode = null,
    bool IsEnabled = true,
    string ScheduleExpression = "06:00",
    int? TriggerDaysBefore = null,
    int? InactivityThresholdDays = null,
    int? MinutesBeforeSession = null,
    string TimeZoneId = "Asia/Kolkata"
);

public record ToggleAutomationRuleRequest(bool IsEnabled);

// =========================================================================
// 7. Consent, Preferences & Suppression
// =========================================================================
public record NotificationPreferenceDto(
    Guid MemberId,
    bool PushEnabled,
    bool WorkoutRemindersEnabled,
    bool MembershipAlertsEnabled,
    bool PaymentReceiptsEnabled,
    bool PromotionalCampaignsEnabled,
    bool FitnessProgressEnabled,
    bool TrainerUpdatesEnabled,
    string? QuietHoursStart,
    string? QuietHoursEnd,
    bool HasConsented,
    bool IsSuppressed,
    DateTime UpdatedAtUtc
);

public record UpdateNotificationPreferenceRequest(
    bool PushEnabled = true,
    bool WorkoutRemindersEnabled = true,
    bool MembershipAlertsEnabled = true,
    bool PaymentReceiptsEnabled = true,
    bool PromotionalCampaignsEnabled = true,
    bool FitnessProgressEnabled = true,
    bool TrainerUpdatesEnabled = true,
    string? QuietHoursStart = null,
    string? QuietHoursEnd = null
);

public record RecordNotificationConsentRequest(
    Guid? MemberId,
    bool HasConsented,
    string ConsentSource = "Member App Settings",
    List<string>? AllowedCategories = null
);

// =========================================================================
// 8. Analytics (FCM Accepted vs Failed vs Queued — zero fabricated receipts)
// =========================================================================
public record NotificationOverviewAnalyticsDto(
    int TotalNotificationsSent,
    int AcceptedByFcmCount,
    int FailedCount,
    int QueuedCount,
    int RetryScheduledCount,
    int InvalidTokenCount,
    int CancelledCount,
    int ActiveRegisteredDevices,
    int AndroidDevices,
    int IosDevices,
    int WebDevices,
    int ActiveCampaigns,
    int ScheduledNotifications,
    int DisabledPreferencesCount,
    double FcmAcceptanceRatePercentage,
    Dictionary<string, int> CategoryBreakdown
);

public record NotificationDailyTrendDto(
    string DateLabel,
    int AcceptedByFcm,
    int Failed,
    int InvalidToken,
    int Queued
);

public record NotificationFailureDiagnosticDto(
    Guid NotificationId,
    Guid MemberId,
    string MemberName,
    string Category,
    string Status,
    string? ErrorCode,
    string? FailureReason,
    int RetryCount,
    DateTime OccurredAtUtc
);

// =========================================================================
// 9. Gym Workflow Shortcuts
// =========================================================================
public record PushWorkoutSplitRequest([Required] Guid MemberId, [Required] string WorkoutTitle, string? Summary = null);
public record PushBmiReportRequest([Required] Guid MemberId, double? Bmi, double? WeightKg, double? BodyFatPercent);
public record PushExpiryReminderRequest([Required] Guid MemberId, int DaysRemaining, string? PlanName = null);
public record PushGymCatalogRequest([Required] Guid MemberId, string? HighlightPlanName = null);
