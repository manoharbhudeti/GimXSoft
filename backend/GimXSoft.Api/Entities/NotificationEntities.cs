using System.ComponentModel.DataAnnotations;

namespace GimXSoft.Api.Entities;

public enum DevicePlatform
{
    Android,
    iOS,
    Web
}

public enum NotificationDeliveryStatus
{
    Queued = 0,
    Processing = 1,
    AcceptedByFCM = 2,
    Failed = 3,
    RetryScheduled = 4,
    InvalidToken = 5,
    Cancelled = 6
}

public enum NotificationTemplateCategory
{
    WorkoutReminder,
    DailyWorkoutPlan,
    MembershipExpiry,
    PaymentConfirmation,
    WelcomeNotification,
    InactivityReminder,
    MembershipRenewal,
    TrainerAssignment,
    FitnessProgress,
    CustomNotification
}

public enum NotificationCampaignStatus
{
    Draft,
    Scheduled,
    Processing,
    Completed,
    Paused,
    Cancelled,
    PartiallyFailed,
    Failed
}

public enum NotificationAudienceSegment
{
    AllActiveMembers,
    ExpiringIn7Days,
    ExpiringIn3Days,
    ExpiredMemberships,
    NewMembersLast14Days,
    PendingPaymentDues,
    WithoutAttendance5Days,
    WithoutAttendance7Days,
    WithAssignedWorkouts,
    Custom
}

public enum NotificationAutomationWorkflow
{
    DailyWorkoutReminder,
    WorkoutSessionReminder,
    MembershipExpiry,
    PaymentConfirmation,
    NewMemberWelcome,
    InactivityAlert,
    WeeklyFitnessSummary,
    TrainerAssignment
}

public class FirebaseIntegration
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }

    [MaxLength(150)]
    public string ProjectId { get; set; } = string.Empty;

    [MaxLength(250)]
    public string WebVapidKey { get; set; } = string.Empty;

    [MaxLength(200)]
    public string WebApiKey { get; set; } = string.Empty;

    [MaxLength(200)]
    public string WebAppId { get; set; } = string.Empty;

    [MaxLength(100)]
    public string MessagingSenderId { get; set; } = string.Empty;

    [MaxLength(200)]
    public string AuthDomain { get; set; } = string.Empty;

    [MaxLength(200)]
    public string StorageBucket { get; set; } = string.Empty;

    public bool AndroidConfigured { get; set; }
    public bool IosConfigured { get; set; }
    public bool WebPushConfigured { get; set; }

    [MaxLength(64)]
    public string DefaultTimeZoneId { get; set; } = "Asia/Kolkata";

    public bool IsEnabled { get; set; } = true;

    [MaxLength(40)]
    public string HealthStatus { get; set; } = "AWAITING_CREDENTIALS"; // READY, AWAITING_CREDENTIALS, DEGRADED

    public int LegacyWhatsAppMessagesArchived { get; set; }
    public DateTime? LastSyncedAtUtc { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }

    public Tenant? Tenant { get; set; }
}

public class MemberDevice
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }
    public Guid MemberId { get; set; }

    [Required]
    [MaxLength(512)]
    public string FcmToken { get; set; } = string.Empty;

    public DevicePlatform Platform { get; set; } = DevicePlatform.Android;

    [Required]
    [MaxLength(160)]
    public string DeviceIdentifier { get; set; } = string.Empty;

    [MaxLength(120)]
    public string? DeviceLabel { get; set; }

    [MaxLength(40)]
    public string? AppVersion { get; set; }

    public bool IsActive { get; set; } = true;
    public bool NotificationPermissionGranted { get; set; } = true;

    public DateTime LastTokenRefreshAt { get; set; } = DateTime.UtcNow;
    public DateTime LastSeenAt { get; set; } = DateTime.UtcNow;
    public DateTime? InvalidatedAt { get; set; }

    [MaxLength(200)]
    public string? InvalidationReason { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public Tenant? Tenant { get; set; }
    public Branch? Branch { get; set; }
    public Member? Member { get; set; }
}

public class NotificationTemplate
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }

    [Required]
    [MaxLength(120)]
    public string TemplateName { get; set; } = string.Empty;

    [Required]
    [MaxLength(100)]
    public string TemplateCode { get; set; } = string.Empty;

    public NotificationTemplateCategory Category { get; set; } = NotificationTemplateCategory.CustomNotification;

    [Required]
    [MaxLength(160)]
    public string NotificationTitle { get; set; } = string.Empty;

    [Required]
    [MaxLength(1000)]
    public string NotificationBody { get; set; } = string.Empty;

    [MaxLength(500)]
    public string? ImageUrl { get; set; }

    [MaxLength(250)]
    public string? DeepLink { get; set; }

    [MaxLength(500)]
    public string VariablesJson { get; set; } = "[]";

    public bool IsActive { get; set; } = true;
    public Guid? CreatedByUserId { get; set; }

    [MaxLength(120)]
    public string CreatedByName { get; set; } = "System";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAt { get; set; }

    public Tenant? Tenant { get; set; }
}

public class NotificationMessage
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }
    public Guid MemberId { get; set; }
    public Guid? MemberDeviceId { get; set; }
    public Guid? TemplateId { get; set; }

    [MaxLength(100)]
    public string? TemplateCode { get; set; }

    public NotificationTemplateCategory Category { get; set; } = NotificationTemplateCategory.CustomNotification;

    [Required]
    [MaxLength(200)]
    public string Title { get; set; } = string.Empty;

    [Required]
    [MaxLength(1500)]
    public string Body { get; set; } = string.Empty;

    [MaxLength(500)]
    public string? ImageUrl { get; set; }

    [MaxLength(250)]
    public string? DeepLink { get; set; }

    public string DataPayloadJson { get; set; } = "{}";

    public NotificationDeliveryStatus Status { get; set; } = NotificationDeliveryStatus.Queued;

    [MaxLength(200)]
    public string? FcmMessageId { get; set; }

    [MaxLength(500)]
    public string? FailureReason { get; set; }

    [MaxLength(80)]
    public string? ErrorCode { get; set; }

    public int RetryCount { get; set; }
    public DateTime? NextRetryAtUtc { get; set; }

    [MaxLength(180)]
    public string? IdempotencyKey { get; set; }

    public Guid? TriggeredByRuleId { get; set; }
    public Guid? CampaignId { get; set; }
    public bool IsTest { get; set; }

    public DateTime? ScheduledForUtc { get; set; }
    public DateTime? SentAtUtc { get; set; }
    public DateTime? AcceptedAtUtc { get; set; }
    public DateTime? ReadInAppAtUtc { get; set; }

    public Guid? CreatedByUserId { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public Tenant? Tenant { get; set; }
    public Branch? Branch { get; set; }
    public Member? Member { get; set; }
    public MemberDevice? MemberDevice { get; set; }
    public NotificationTemplate? Template { get; set; }
}

public class NotificationCampaign
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }

    [Required]
    [MaxLength(150)]
    public string Name { get; set; } = string.Empty;

    [MaxLength(500)]
    public string? Description { get; set; }

    public NotificationAudienceSegment AudienceSegment { get; set; } = NotificationAudienceSegment.AllActiveMembers;
    public Guid? SpecificPlanId { get; set; }
    public string? CustomMemberIdsJson { get; set; }

    public Guid? TemplateId { get; set; }

    [MaxLength(100)]
    public string? TemplateCode { get; set; }

    [Required]
    [MaxLength(200)]
    public string Title { get; set; } = string.Empty;

    [Required]
    [MaxLength(1500)]
    public string Body { get; set; } = string.Empty;

    [MaxLength(500)]
    public string? ImageUrl { get; set; }

    [MaxLength(250)]
    public string? DeepLink { get; set; }

    public NotificationCampaignStatus Status { get; set; } = NotificationCampaignStatus.Draft;

    [MaxLength(180)]
    public string? IdempotencyKey { get; set; }

    public DateTime? ScheduledAtUtc { get; set; }
    public DateTime? StartedAtUtc { get; set; }
    public DateTime? CompletedAtUtc { get; set; }

    public int TotalRecipients { get; set; }
    public int TargetedDevicesCount { get; set; }
    public int QueuedCount { get; set; }
    public int AcceptedByFcmCount { get; set; }
    public int FailedCount { get; set; }
    public int InvalidTokenCount { get; set; }
    public int RetryScheduledCount { get; set; }
    public int SuppressedCount { get; set; }

    public Guid? CreatedByUserId { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }

    public Tenant? Tenant { get; set; }
    public Branch? Branch { get; set; }
    public MembershipPlan? SpecificPlan { get; set; }
    public NotificationTemplate? Template { get; set; }
    public ICollection<NotificationCampaignRecipient> Recipients { get; set; } = new List<NotificationCampaignRecipient>();
}

public class NotificationCampaignRecipient
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid CampaignId { get; set; }
    public Guid MemberId { get; set; }
    public Guid? MemberDeviceId { get; set; }

    [MaxLength(120)]
    public string MemberName { get; set; } = string.Empty;

    public DevicePlatform? Platform { get; set; }

    public NotificationDeliveryStatus Status { get; set; } = NotificationDeliveryStatus.Queued;

    [MaxLength(200)]
    public string? FcmMessageId { get; set; }

    public int AttemptCount { get; set; }
    public DateTime? LastAttemptAtUtc { get; set; }
    public DateTime? NextRetryAtUtc { get; set; }

    [MaxLength(500)]
    public string? FailureReason { get; set; }

    [MaxLength(80)]
    public string? ErrorCode { get; set; }

    public DateTime? ProcessedAtUtc { get; set; }

    public Tenant? Tenant { get; set; }
    public NotificationCampaign? Campaign { get; set; }
    public Member? Member { get; set; }
    public MemberDevice? MemberDevice { get; set; }
}

public class NotificationAutomationRule
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }

    [Required]
    [MaxLength(140)]
    public string Name { get; set; } = string.Empty;

    public NotificationAutomationWorkflow WorkflowType { get; set; } = NotificationAutomationWorkflow.DailyWorkoutReminder;
    public Guid? TemplateId { get; set; }

    [MaxLength(100)]
    public string? TemplateCode { get; set; }

    public bool IsEnabled { get; set; } = true;

    [MaxLength(64)]
    public string ScheduleExpression { get; set; } = "06:00"; // e.g., 06:00, offset:-30m, days:7,3,0

    public int? TriggerDaysBefore { get; set; }
    public int? InactivityThresholdDays { get; set; }
    public int? MinutesBeforeSession { get; set; }

    [MaxLength(64)]
    public string TimeZoneId { get; set; } = "Asia/Kolkata";

    public DateTime? LastExecutedAtUtc { get; set; }
    public int TotalExecutions { get; set; }
    public int AcceptedDispatches { get; set; }
    public int FailedDispatches { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }

    public Tenant? Tenant { get; set; }
    public Branch? Branch { get; set; }
    public NotificationTemplate? Template { get; set; }
}

public class NotificationPreference
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid MemberId { get; set; }

    public bool PushEnabled { get; set; } = true;
    public bool WorkoutRemindersEnabled { get; set; } = true;
    public bool MembershipAlertsEnabled { get; set; } = true;
    public bool PaymentReceiptsEnabled { get; set; } = true;
    public bool PromotionalCampaignsEnabled { get; set; } = true;
    public bool FitnessProgressEnabled { get; set; } = true;
    public bool TrainerUpdatesEnabled { get; set; } = true;

    [MaxLength(10)]
    public string? QuietHoursStart { get; set; } // e.g., 22:00

    [MaxLength(10)]
    public string? QuietHoursEnd { get; set; } // e.g., 06:00

    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;

    public Tenant? Tenant { get; set; }
    public Member? Member { get; set; }
}

public class NotificationConsent
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid MemberId { get; set; }

    public bool HasConsented { get; set; } = true;

    [MaxLength(120)]
    public string ConsentSource { get; set; } = "Member App Push Onboarding";

    public DateTime ConsentedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? RevokedAtUtc { get; set; }

    [MaxLength(500)]
    public string AllowedCategoriesJson { get; set; } = "[\"WorkoutReminder\",\"DailyWorkoutPlan\",\"MembershipExpiry\",\"PaymentConfirmation\",\"WelcomeNotification\",\"InactivityReminder\",\"MembershipRenewal\",\"TrainerAssignment\",\"FitnessProgress\",\"CustomNotification\"]";

    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;

    public Tenant? Tenant { get; set; }
    public Member? Member { get; set; }
}

public class NotificationSuppression
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid MemberId { get; set; }

    [MaxLength(200)]
    public string Reason { get; set; } = "Member opted out of push notifications";

    public Guid? SuppressedByUserId { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime SuppressedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? LiftedAtUtc { get; set; }

    public Tenant? Tenant { get; set; }
    public Member? Member { get; set; }
}

public class NotificationDeliveryAttempt
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid? NotificationMessageId { get; set; }
    public Guid? CampaignRecipientId { get; set; }
    public Guid MemberId { get; set; }
    public Guid? MemberDeviceId { get; set; }

    public int AttemptNumber { get; set; } = 1;
    public NotificationDeliveryStatus Status { get; set; }

    [MaxLength(200)]
    public string? FcmMessageId { get; set; }

    [MaxLength(80)]
    public string? FcmErrorCode { get; set; }

    [MaxLength(500)]
    public string? FailureReason { get; set; }

    public int? HttpStatusCode { get; set; }
    public DateTime AttemptedAtUtc { get; set; } = DateTime.UtcNow;

    public Tenant? Tenant { get; set; }
    public NotificationMessage? NotificationMessage { get; set; }
    public NotificationCampaignRecipient? CampaignRecipient { get; set; }
    public MemberDevice? MemberDevice { get; set; }
}
