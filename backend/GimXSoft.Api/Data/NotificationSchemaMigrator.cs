using System.Data;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Data;

/// <summary>
/// Safely upgrades existing SQLite or PostgreSQL databases to include Users.MemberId
/// and all Firebase Cloud Messaging notification tables while preserving historical
/// WhatsAppMessages, WhatsAppCampaigns, WhatsAppTemplates, and audit data intact.
/// </summary>
public static class NotificationSchemaMigrator
{
    public static async Task EnsureSchemaUpdatedAsync(ApplicationDbContext context)
    {
        var provider = context.Database.ProviderName ?? string.Empty;
        if (provider.Contains("InMemory", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        if (provider.Contains("Npgsql", StringComparison.OrdinalIgnoreCase))
        {
            await ApplyPostgresMigrationAsync(context);
        }
        else if (provider.Contains("Sqlite", StringComparison.OrdinalIgnoreCase))
        {
            await ApplySqliteMigrationAsync(context);
        }
    }

    private static async Task ExecuteRawDdlAsync(
        ApplicationDbContext context,
        IEnumerable<string> statements,
        bool ignoreAlterColumnExists = false)
    {
        var connection = context.Database.GetDbConnection();
        var shouldClose = connection.State != ConnectionState.Open;
        if (shouldClose)
        {
            await connection.OpenAsync();
        }

        try
        {
            foreach (var sql in statements)
            {
                try
                {
                    await using var command = connection.CreateCommand();
                    command.CommandText = sql;
                    await command.ExecuteNonQueryAsync();
                }
                catch (Exception ex) when (
                    ignoreAlterColumnExists
                    && sql.TrimStart().StartsWith("ALTER TABLE", StringComparison.OrdinalIgnoreCase)
                    && ex.Message.Contains("duplicate column name", StringComparison.OrdinalIgnoreCase))
                {
                    // Expected when Users.MemberId already exists on an upgraded SQLite database.
                }
            }
        }
        finally
        {
            if (shouldClose && connection.State == ConnectionState.Open)
            {
                await connection.CloseAsync();
            }
        }
    }

    private static async Task ApplySqliteMigrationAsync(ApplicationDbContext context)
    {
        var statements = new[]
        {
            "ALTER TABLE Users ADD COLUMN MemberId TEXT NULL;",
            @"CREATE TABLE IF NOT EXISTS FirebaseIntegrations (
                Id TEXT NOT NULL CONSTRAINT PK_FirebaseIntegrations PRIMARY KEY,
                TenantId TEXT NOT NULL,
                ProjectId TEXT NOT NULL DEFAULT '',
                WebVapidKey TEXT NOT NULL DEFAULT '',
                WebApiKey TEXT NOT NULL DEFAULT '',
                WebAppId TEXT NOT NULL DEFAULT '',
                MessagingSenderId TEXT NOT NULL DEFAULT '',
                AuthDomain TEXT NOT NULL DEFAULT '',
                StorageBucket TEXT NOT NULL DEFAULT '',
                AndroidConfigured INTEGER NOT NULL DEFAULT 0,
                IosConfigured INTEGER NOT NULL DEFAULT 0,
                WebPushConfigured INTEGER NOT NULL DEFAULT 0,
                DefaultTimeZoneId TEXT NOT NULL DEFAULT 'Asia/Kolkata',
                IsEnabled INTEGER NOT NULL DEFAULT 1,
                HealthStatus TEXT NOT NULL DEFAULT 'AWAITING_CREDENTIALS',
                LegacyWhatsAppMessagesArchived INTEGER NOT NULL DEFAULT 0,
                LastSyncedAtUtc TEXT NULL,
                CreatedAtUtc TEXT NOT NULL,
                UpdatedAtUtc TEXT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_FirebaseIntegrations_TenantId ON FirebaseIntegrations (TenantId);",
            @"CREATE TABLE IF NOT EXISTS MemberDevices (
                Id TEXT NOT NULL CONSTRAINT PK_MemberDevices PRIMARY KEY,
                TenantId TEXT NOT NULL,
                BranchId TEXT NULL,
                MemberId TEXT NOT NULL,
                FcmToken TEXT NOT NULL,
                Platform INTEGER NOT NULL,
                DeviceIdentifier TEXT NOT NULL,
                DeviceLabel TEXT NULL,
                AppVersion TEXT NULL,
                IsActive INTEGER NOT NULL DEFAULT 1,
                NotificationPermissionGranted INTEGER NOT NULL DEFAULT 1,
                LastTokenRefreshAt TEXT NOT NULL,
                LastSeenAt TEXT NOT NULL,
                InvalidatedAt TEXT NULL,
                InvalidationReason TEXT NULL,
                CreatedAt TEXT NOT NULL,
                UpdatedAt TEXT NOT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_MemberDevices_TenantId_MemberId_DeviceIdentifier ON MemberDevices (TenantId, MemberId, DeviceIdentifier);",
            "CREATE INDEX IF NOT EXISTS IX_MemberDevices_TenantId_FcmToken ON MemberDevices (TenantId, FcmToken);",
            "CREATE INDEX IF NOT EXISTS IX_MemberDevices_TenantId_MemberId_IsActive ON MemberDevices (TenantId, MemberId, IsActive);",
            @"CREATE TABLE IF NOT EXISTS NotificationTemplates (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationTemplates PRIMARY KEY,
                TenantId TEXT NOT NULL,
                TemplateName TEXT NOT NULL,
                TemplateCode TEXT NOT NULL,
                Category INTEGER NOT NULL,
                NotificationTitle TEXT NOT NULL,
                NotificationBody TEXT NOT NULL,
                ImageUrl TEXT NULL,
                DeepLink TEXT NULL,
                VariablesJson TEXT NOT NULL DEFAULT '[]',
                IsActive INTEGER NOT NULL DEFAULT 1,
                CreatedByUserId TEXT NULL,
                CreatedByName TEXT NOT NULL DEFAULT 'System',
                CreatedAt TEXT NOT NULL,
                UpdatedAt TEXT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_NotificationTemplates_TenantId_TemplateCode ON NotificationTemplates (TenantId, TemplateCode);",
            @"CREATE TABLE IF NOT EXISTS NotificationMessages (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationMessages PRIMARY KEY,
                TenantId TEXT NOT NULL,
                BranchId TEXT NULL,
                MemberId TEXT NOT NULL,
                MemberDeviceId TEXT NULL,
                TemplateId TEXT NULL,
                TemplateCode TEXT NULL,
                Category INTEGER NOT NULL,
                Title TEXT NOT NULL,
                Body TEXT NOT NULL,
                ImageUrl TEXT NULL,
                DeepLink TEXT NULL,
                DataPayloadJson TEXT NOT NULL DEFAULT '{}',
                Status INTEGER NOT NULL,
                FcmMessageId TEXT NULL,
                FailureReason TEXT NULL,
                ErrorCode TEXT NULL,
                RetryCount INTEGER NOT NULL DEFAULT 0,
                NextRetryAtUtc TEXT NULL,
                IdempotencyKey TEXT NULL,
                TriggeredByRuleId TEXT NULL,
                CampaignId TEXT NULL,
                IsTest INTEGER NOT NULL DEFAULT 0,
                ScheduledForUtc TEXT NULL,
                SentAtUtc TEXT NULL,
                AcceptedAtUtc TEXT NULL,
                ReadInAppAtUtc TEXT NULL,
                CreatedByUserId TEXT NULL,
                CreatedAtUtc TEXT NOT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_NotificationMessages_TenantId_IdempotencyKey ON NotificationMessages (TenantId, IdempotencyKey);",
            "CREATE INDEX IF NOT EXISTS IX_NotificationMessages_TenantId_Status_NextRetryAtUtc ON NotificationMessages (TenantId, Status, NextRetryAtUtc);",
            "CREATE INDEX IF NOT EXISTS IX_NotificationMessages_TenantId_MemberId_CreatedAtUtc ON NotificationMessages (TenantId, MemberId, CreatedAtUtc);",
            @"CREATE TABLE IF NOT EXISTS NotificationCampaigns (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationCampaigns PRIMARY KEY,
                TenantId TEXT NOT NULL,
                BranchId TEXT NULL,
                Name TEXT NOT NULL,
                Description TEXT NULL,
                AudienceSegment INTEGER NOT NULL,
                SpecificPlanId TEXT NULL,
                CustomMemberIdsJson TEXT NULL,
                TemplateId TEXT NULL,
                TemplateCode TEXT NULL,
                Title TEXT NOT NULL,
                Body TEXT NOT NULL,
                ImageUrl TEXT NULL,
                DeepLink TEXT NULL,
                Status INTEGER NOT NULL,
                IdempotencyKey TEXT NULL,
                ScheduledAtUtc TEXT NULL,
                StartedAtUtc TEXT NULL,
                CompletedAtUtc TEXT NULL,
                TotalRecipients INTEGER NOT NULL DEFAULT 0,
                TargetedDevicesCount INTEGER NOT NULL DEFAULT 0,
                QueuedCount INTEGER NOT NULL DEFAULT 0,
                AcceptedByFcmCount INTEGER NOT NULL DEFAULT 0,
                FailedCount INTEGER NOT NULL DEFAULT 0,
                InvalidTokenCount INTEGER NOT NULL DEFAULT 0,
                RetryScheduledCount INTEGER NOT NULL DEFAULT 0,
                SuppressedCount INTEGER NOT NULL DEFAULT 0,
                CreatedByUserId TEXT NULL,
                CreatedAtUtc TEXT NOT NULL,
                UpdatedAtUtc TEXT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_NotificationCampaigns_TenantId_IdempotencyKey ON NotificationCampaigns (TenantId, IdempotencyKey);",
            @"CREATE TABLE IF NOT EXISTS NotificationCampaignRecipients (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationCampaignRecipients PRIMARY KEY,
                TenantId TEXT NOT NULL,
                CampaignId TEXT NOT NULL,
                MemberId TEXT NOT NULL,
                MemberDeviceId TEXT NULL,
                MemberName TEXT NOT NULL DEFAULT '',
                Platform INTEGER NULL,
                Status INTEGER NOT NULL,
                FcmMessageId TEXT NULL,
                AttemptCount INTEGER NOT NULL DEFAULT 0,
                LastAttemptAtUtc TEXT NULL,
                NextRetryAtUtc TEXT NULL,
                FailureReason TEXT NULL,
                ErrorCode TEXT NULL,
                ProcessedAtUtc TEXT NULL
            );",
            "CREATE INDEX IF NOT EXISTS IX_NotificationCampaignRecipients_Tenant_Campaign_Member_Device ON NotificationCampaignRecipients (TenantId, CampaignId, MemberId, MemberDeviceId);",
            @"CREATE TABLE IF NOT EXISTS NotificationAutomationRules (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationAutomationRules PRIMARY KEY,
                TenantId TEXT NOT NULL,
                BranchId TEXT NULL,
                Name TEXT NOT NULL,
                WorkflowType INTEGER NOT NULL,
                TemplateId TEXT NULL,
                TemplateCode TEXT NULL,
                IsEnabled INTEGER NOT NULL DEFAULT 1,
                ScheduleExpression TEXT NOT NULL DEFAULT '06:00',
                TriggerDaysBefore INTEGER NULL,
                InactivityThresholdDays INTEGER NULL,
                MinutesBeforeSession INTEGER NULL,
                TimeZoneId TEXT NOT NULL DEFAULT 'Asia/Kolkata',
                LastExecutedAtUtc TEXT NULL,
                TotalExecutions INTEGER NOT NULL DEFAULT 0,
                AcceptedDispatches INTEGER NOT NULL DEFAULT 0,
                FailedDispatches INTEGER NOT NULL DEFAULT 0,
                CreatedAtUtc TEXT NOT NULL,
                UpdatedAtUtc TEXT NULL
            );",
            "CREATE INDEX IF NOT EXISTS IX_NotificationAutomationRules_Tenant_Workflow_Branch ON NotificationAutomationRules (TenantId, WorkflowType, BranchId);",
            @"CREATE TABLE IF NOT EXISTS NotificationPreferences (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationPreferences PRIMARY KEY,
                TenantId TEXT NOT NULL,
                MemberId TEXT NOT NULL,
                PushEnabled INTEGER NOT NULL DEFAULT 1,
                WorkoutRemindersEnabled INTEGER NOT NULL DEFAULT 1,
                MembershipAlertsEnabled INTEGER NOT NULL DEFAULT 1,
                PaymentReceiptsEnabled INTEGER NOT NULL DEFAULT 1,
                PromotionalCampaignsEnabled INTEGER NOT NULL DEFAULT 1,
                FitnessProgressEnabled INTEGER NOT NULL DEFAULT 1,
                TrainerUpdatesEnabled INTEGER NOT NULL DEFAULT 1,
                QuietHoursStart TEXT NULL,
                QuietHoursEnd TEXT NULL,
                UpdatedAtUtc TEXT NOT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_NotificationPreferences_TenantId_MemberId ON NotificationPreferences (TenantId, MemberId);",
            @"CREATE TABLE IF NOT EXISTS NotificationConsents (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationConsents PRIMARY KEY,
                TenantId TEXT NOT NULL,
                MemberId TEXT NOT NULL,
                HasConsented INTEGER NOT NULL DEFAULT 1,
                ConsentSource TEXT NOT NULL DEFAULT 'Member App Push Onboarding',
                ConsentedAtUtc TEXT NOT NULL,
                RevokedAtUtc TEXT NULL,
                AllowedCategoriesJson TEXT NOT NULL DEFAULT '[]',
                UpdatedAtUtc TEXT NOT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_NotificationConsents_TenantId_MemberId ON NotificationConsents (TenantId, MemberId);",
            @"CREATE TABLE IF NOT EXISTS NotificationSuppressions (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationSuppressions PRIMARY KEY,
                TenantId TEXT NOT NULL,
                MemberId TEXT NOT NULL,
                Reason TEXT NOT NULL DEFAULT '',
                SuppressedByUserId TEXT NULL,
                IsActive INTEGER NOT NULL DEFAULT 1,
                SuppressedAtUtc TEXT NOT NULL,
                LiftedAtUtc TEXT NULL
            );",
            "CREATE INDEX IF NOT EXISTS IX_NotificationSuppressions_Tenant_Member_Active ON NotificationSuppressions (TenantId, MemberId, IsActive);",
            @"CREATE TABLE IF NOT EXISTS NotificationDeliveryAttempts (
                Id TEXT NOT NULL CONSTRAINT PK_NotificationDeliveryAttempts PRIMARY KEY,
                TenantId TEXT NOT NULL,
                NotificationMessageId TEXT NULL,
                CampaignRecipientId TEXT NULL,
                MemberId TEXT NOT NULL,
                MemberDeviceId TEXT NULL,
                AttemptNumber INTEGER NOT NULL DEFAULT 1,
                Status INTEGER NOT NULL,
                FcmMessageId TEXT NULL,
                FcmErrorCode TEXT NULL,
                FailureReason TEXT NULL,
                HttpStatusCode INTEGER NULL,
                AttemptedAtUtc TEXT NOT NULL
            );",
            "CREATE INDEX IF NOT EXISTS IX_NotificationDeliveryAttempts_Tenant_Msg_Attempt ON NotificationDeliveryAttempts (TenantId, NotificationMessageId, AttemptNumber);",
            @"CREATE TABLE IF NOT EXISTS PlatformSaaSInvoices (
                Id TEXT NOT NULL CONSTRAINT PK_PlatformSaaSInvoices PRIMARY KEY,
                TenantId TEXT NOT NULL,
                InvoiceNumber TEXT NOT NULL,
                AdminName TEXT NOT NULL,
                GymName TEXT NOT NULL,
                Channel TEXT NOT NULL DEFAULT 'UPI AutoPay',
                Amount NUMERIC NOT NULL DEFAULT 0,
                Status TEXT NOT NULL DEFAULT 'Settled',
                CreatedAtUtc TEXT NOT NULL,
                SettledAtUtc TEXT NULL
            );",
            "CREATE UNIQUE INDEX IF NOT EXISTS IX_PlatformSaaSInvoices_InvoiceNumber ON PlatformSaaSInvoices (InvoiceNumber);"
        };

        await ExecuteRawDdlAsync(context, statements, ignoreAlterColumnExists: true);
    }

    private static async Task ApplyPostgresMigrationAsync(ApplicationDbContext context)
    {
        var statements = new[]
        {
            @"ALTER TABLE ""Users"" ADD COLUMN IF NOT EXISTS ""MemberId"" uuid NULL;",
            @"CREATE TABLE IF NOT EXISTS ""FirebaseIntegrations"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""ProjectId"" varchar(150) NOT NULL DEFAULT '',
                ""WebVapidKey"" varchar(250) NOT NULL DEFAULT '',
                ""WebApiKey"" varchar(200) NOT NULL DEFAULT '',
                ""WebAppId"" varchar(200) NOT NULL DEFAULT '',
                ""MessagingSenderId"" varchar(100) NOT NULL DEFAULT '',
                ""AuthDomain"" varchar(200) NOT NULL DEFAULT '',
                ""StorageBucket"" varchar(200) NOT NULL DEFAULT '',
                ""AndroidConfigured"" boolean NOT NULL DEFAULT false,
                ""IosConfigured"" boolean NOT NULL DEFAULT false,
                ""WebPushConfigured"" boolean NOT NULL DEFAULT false,
                ""DefaultTimeZoneId"" varchar(64) NOT NULL DEFAULT 'Asia/Kolkata',
                ""IsEnabled"" boolean NOT NULL DEFAULT true,
                ""HealthStatus"" varchar(40) NOT NULL DEFAULT 'AWAITING_CREDENTIALS',
                ""LegacyWhatsAppMessagesArchived"" integer NOT NULL DEFAULT 0,
                ""LastSyncedAtUtc"" timestamp with time zone NULL,
                ""CreatedAtUtc"" timestamp with time zone NOT NULL,
                ""UpdatedAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_FirebaseIntegrations_TenantId"" ON ""FirebaseIntegrations"" (""TenantId"");",
            @"CREATE TABLE IF NOT EXISTS ""MemberDevices"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""BranchId"" uuid NULL,
                ""MemberId"" uuid NOT NULL,
                ""FcmToken"" varchar(512) NOT NULL,
                ""Platform"" integer NOT NULL,
                ""DeviceIdentifier"" varchar(160) NOT NULL,
                ""DeviceLabel"" varchar(120) NULL,
                ""AppVersion"" varchar(40) NULL,
                ""IsActive"" boolean NOT NULL DEFAULT true,
                ""NotificationPermissionGranted"" boolean NOT NULL DEFAULT true,
                ""LastTokenRefreshAt"" timestamp with time zone NOT NULL,
                ""LastSeenAt"" timestamp with time zone NOT NULL,
                ""InvalidatedAt"" timestamp with time zone NULL,
                ""InvalidationReason"" varchar(200) NULL,
                ""CreatedAt"" timestamp with time zone NOT NULL,
                ""UpdatedAt"" timestamp with time zone NOT NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_MemberDevices_TenantId_MemberId_DeviceIdentifier"" ON ""MemberDevices"" (""TenantId"", ""MemberId"", ""DeviceIdentifier"");",
            @"CREATE INDEX IF NOT EXISTS ""IX_MemberDevices_TenantId_FcmToken"" ON ""MemberDevices"" (""TenantId"", ""FcmToken"");",
            @"CREATE INDEX IF NOT EXISTS ""IX_MemberDevices_TenantId_MemberId_IsActive"" ON ""MemberDevices"" (""TenantId"", ""MemberId"", ""IsActive"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationTemplates"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""TemplateName"" varchar(120) NOT NULL,
                ""TemplateCode"" varchar(100) NOT NULL,
                ""Category"" integer NOT NULL,
                ""NotificationTitle"" varchar(160) NOT NULL,
                ""NotificationBody"" varchar(1000) NOT NULL,
                ""ImageUrl"" varchar(500) NULL,
                ""DeepLink"" varchar(250) NULL,
                ""VariablesJson"" varchar(500) NOT NULL DEFAULT '[]',
                ""IsActive"" boolean NOT NULL DEFAULT true,
                ""CreatedByUserId"" uuid NULL,
                ""CreatedByName"" varchar(120) NOT NULL DEFAULT 'System',
                ""CreatedAt"" timestamp with time zone NOT NULL,
                ""UpdatedAt"" timestamp with time zone NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_NotificationTemplates_TenantId_TemplateCode"" ON ""NotificationTemplates"" (""TenantId"", ""TemplateCode"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationMessages"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""BranchId"" uuid NULL,
                ""MemberId"" uuid NOT NULL,
                ""MemberDeviceId"" uuid NULL,
                ""TemplateId"" uuid NULL,
                ""TemplateCode"" varchar(100) NULL,
                ""Category"" integer NOT NULL,
                ""Title"" varchar(200) NOT NULL,
                ""Body"" varchar(1500) NOT NULL,
                ""ImageUrl"" varchar(500) NULL,
                ""DeepLink"" varchar(250) NULL,
                ""DataPayloadJson"" text NOT NULL DEFAULT '{}',
                ""Status"" integer NOT NULL,
                ""FcmMessageId"" varchar(200) NULL,
                ""FailureReason"" varchar(500) NULL,
                ""ErrorCode"" varchar(80) NULL,
                ""RetryCount"" integer NOT NULL DEFAULT 0,
                ""NextRetryAtUtc"" timestamp with time zone NULL,
                ""IdempotencyKey"" varchar(180) NULL,
                ""TriggeredByRuleId"" uuid NULL,
                ""CampaignId"" uuid NULL,
                ""IsTest"" boolean NOT NULL DEFAULT false,
                ""ScheduledForUtc"" timestamp with time zone NULL,
                ""SentAtUtc"" timestamp with time zone NULL,
                ""AcceptedAtUtc"" timestamp with time zone NULL,
                ""ReadInAppAtUtc"" timestamp with time zone NULL,
                ""CreatedByUserId"" uuid NULL,
                ""CreatedAtUtc"" timestamp with time zone NOT NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_NotificationMessages_TenantId_IdempotencyKey"" ON ""NotificationMessages"" (""TenantId"", ""IdempotencyKey"");",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationMessages_TenantId_Status_NextRetryAtUtc"" ON ""NotificationMessages"" (""TenantId"", ""Status"", ""NextRetryAtUtc"");",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationMessages_TenantId_MemberId_CreatedAtUtc"" ON ""NotificationMessages"" (""TenantId"", ""MemberId"", ""CreatedAtUtc"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationCampaigns"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""BranchId"" uuid NULL,
                ""Name"" varchar(150) NOT NULL,
                ""Description"" varchar(500) NULL,
                ""AudienceSegment"" integer NOT NULL,
                ""SpecificPlanId"" uuid NULL,
                ""CustomMemberIdsJson"" text NULL,
                ""TemplateId"" uuid NULL,
                ""TemplateCode"" varchar(100) NULL,
                ""Title"" varchar(200) NOT NULL,
                ""Body"" varchar(1500) NOT NULL,
                ""ImageUrl"" varchar(500) NULL,
                ""DeepLink"" varchar(250) NULL,
                ""Status"" integer NOT NULL,
                ""IdempotencyKey"" varchar(180) NULL,
                ""ScheduledAtUtc"" timestamp with time zone NULL,
                ""StartedAtUtc"" timestamp with time zone NULL,
                ""CompletedAtUtc"" timestamp with time zone NULL,
                ""TotalRecipients"" integer NOT NULL DEFAULT 0,
                ""TargetedDevicesCount"" integer NOT NULL DEFAULT 0,
                ""QueuedCount"" integer NOT NULL DEFAULT 0,
                ""AcceptedByFcmCount"" integer NOT NULL DEFAULT 0,
                ""FailedCount"" integer NOT NULL DEFAULT 0,
                ""InvalidTokenCount"" integer NOT NULL DEFAULT 0,
                ""RetryScheduledCount"" integer NOT NULL DEFAULT 0,
                ""SuppressedCount"" integer NOT NULL DEFAULT 0,
                ""CreatedByUserId"" uuid NULL,
                ""CreatedAtUtc"" timestamp with time zone NOT NULL,
                ""UpdatedAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_NotificationCampaigns_TenantId_IdempotencyKey"" ON ""NotificationCampaigns"" (""TenantId"", ""IdempotencyKey"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationCampaignRecipients"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""CampaignId"" uuid NOT NULL,
                ""MemberId"" uuid NOT NULL,
                ""MemberDeviceId"" uuid NULL,
                ""MemberName"" varchar(120) NOT NULL DEFAULT '',
                ""Platform"" integer NULL,
                ""Status"" integer NOT NULL,
                ""FcmMessageId"" varchar(200) NULL,
                ""AttemptCount"" integer NOT NULL DEFAULT 0,
                ""LastAttemptAtUtc"" timestamp with time zone NULL,
                ""NextRetryAtUtc"" timestamp with time zone NULL,
                ""FailureReason"" varchar(500) NULL,
                ""ErrorCode"" varchar(80) NULL,
                ""ProcessedAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationCampaignRecipients_Tenant_Campaign_Member_Device"" ON ""NotificationCampaignRecipients"" (""TenantId"", ""CampaignId"", ""MemberId"", ""MemberDeviceId"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationAutomationRules"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""BranchId"" uuid NULL,
                ""Name"" varchar(140) NOT NULL,
                ""WorkflowType"" integer NOT NULL,
                ""TemplateId"" uuid NULL,
                ""TemplateCode"" varchar(100) NULL,
                ""IsEnabled"" boolean NOT NULL DEFAULT true,
                ""ScheduleExpression"" varchar(64) NOT NULL DEFAULT '06:00',
                ""TriggerDaysBefore"" integer NULL,
                ""InactivityThresholdDays"" integer NULL,
                ""MinutesBeforeSession"" integer NULL,
                ""TimeZoneId"" varchar(64) NOT NULL DEFAULT 'Asia/Kolkata',
                ""LastExecutedAtUtc"" timestamp with time zone NULL,
                ""TotalExecutions"" integer NOT NULL DEFAULT 0,
                ""AcceptedDispatches"" integer NOT NULL DEFAULT 0,
                ""FailedDispatches"" integer NOT NULL DEFAULT 0,
                ""CreatedAtUtc"" timestamp with time zone NOT NULL,
                ""UpdatedAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationAutomationRules_Tenant_Workflow_Branch"" ON ""NotificationAutomationRules"" (""TenantId"", ""WorkflowType"", ""BranchId"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationPreferences"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""MemberId"" uuid NOT NULL,
                ""PushEnabled"" boolean NOT NULL DEFAULT true,
                ""WorkoutRemindersEnabled"" boolean NOT NULL DEFAULT true,
                ""MembershipAlertsEnabled"" boolean NOT NULL DEFAULT true,
                ""PaymentReceiptsEnabled"" boolean NOT NULL DEFAULT true,
                ""PromotionalCampaignsEnabled"" boolean NOT NULL DEFAULT true,
                ""FitnessProgressEnabled"" boolean NOT NULL DEFAULT true,
                ""TrainerUpdatesEnabled"" boolean NOT NULL DEFAULT true,
                ""QuietHoursStart"" varchar(10) NULL,
                ""QuietHoursEnd"" varchar(10) NULL,
                ""UpdatedAtUtc"" timestamp with time zone NOT NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_NotificationPreferences_TenantId_MemberId"" ON ""NotificationPreferences"" (""TenantId"", ""MemberId"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationConsents"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""MemberId"" uuid NOT NULL,
                ""HasConsented"" boolean NOT NULL DEFAULT true,
                ""ConsentSource"" varchar(120) NOT NULL DEFAULT 'Member App Push Onboarding',
                ""ConsentedAtUtc"" timestamp with time zone NOT NULL,
                ""RevokedAtUtc"" timestamp with time zone NULL,
                ""AllowedCategoriesJson"" varchar(500) NOT NULL DEFAULT '[]',
                ""UpdatedAtUtc"" timestamp with time zone NOT NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_NotificationConsents_TenantId_MemberId"" ON ""NotificationConsents"" (""TenantId"", ""MemberId"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationSuppressions"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""MemberId"" uuid NOT NULL,
                ""Reason"" varchar(200) NOT NULL DEFAULT '',
                ""SuppressedByUserId"" uuid NULL,
                ""IsActive"" boolean NOT NULL DEFAULT true,
                ""SuppressedAtUtc"" timestamp with time zone NOT NULL,
                ""LiftedAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationSuppressions_Tenant_Member_Active"" ON ""NotificationSuppressions"" (""TenantId"", ""MemberId"", ""IsActive"");",
            @"CREATE TABLE IF NOT EXISTS ""NotificationDeliveryAttempts"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""NotificationMessageId"" uuid NULL,
                ""CampaignRecipientId"" uuid NULL,
                ""MemberId"" uuid NOT NULL,
                ""MemberDeviceId"" uuid NULL,
                ""AttemptNumber"" integer NOT NULL DEFAULT 1,
                ""Status"" integer NOT NULL,
                ""FcmMessageId"" varchar(200) NULL,
                ""FcmErrorCode"" varchar(80) NULL,
                ""FailureReason"" varchar(500) NULL,
                ""HttpStatusCode"" integer NULL,
                ""AttemptedAtUtc"" timestamp with time zone NOT NULL
            );",
            @"CREATE INDEX IF NOT EXISTS ""IX_NotificationDeliveryAttempts_Tenant_Msg_Attempt"" ON ""NotificationDeliveryAttempts"" (""TenantId"", ""NotificationMessageId"", ""AttemptNumber"");",
            @"CREATE TABLE IF NOT EXISTS ""PlatformSaaSInvoices"" (
                ""Id"" uuid NOT NULL PRIMARY KEY,
                ""TenantId"" uuid NOT NULL,
                ""InvoiceNumber"" varchar(40) NOT NULL,
                ""AdminName"" varchar(120) NOT NULL,
                ""GymName"" varchar(120) NOT NULL,
                ""Channel"" varchar(60) NOT NULL DEFAULT 'UPI AutoPay',
                ""Amount"" numeric(18,2) NOT NULL DEFAULT 0,
                ""Status"" varchar(30) NOT NULL DEFAULT 'Settled',
                ""CreatedAtUtc"" timestamp with time zone NOT NULL,
                ""SettledAtUtc"" timestamp with time zone NULL
            );",
            @"CREATE UNIQUE INDEX IF NOT EXISTS ""IX_PlatformSaaSInvoices_InvoiceNumber"" ON ""PlatformSaaSInvoices"" (""InvoiceNumber"");"
        };

        await ExecuteRawDdlAsync(context, statements);
    }
}
