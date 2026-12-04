# GIMXSOFT — WhatsApp to Firebase Cloud Messaging Migration Guide

## 1. Module & Symbol Mapping

| Legacy WhatsApp Component | Replaced / Migrated Module | Historical Status |
|---|---|---|
| `WhatsAppController` (`/api/whatsapp/*`) | `NotificationsController` (`/api/notifications/*`) + `MemberPortalController` | Removed active Meta endpoints |
| `WhatsAppHub` (`/hubs/whatsapp`) | Authenticated `NotificationHub` (`/hubs/notifications`) | Removed unauthenticated group join |
| `IWhatsAppCloudApiClient` | `IFcmSender` / `FirebaseAdminFcmSender` (`FirebaseAdmin` SDK) | Removed Meta Graph API HTTP client |
| `WhatsAppSchedulerBackgroundService` | `NotificationSchedulerBackgroundService` | Upgraded to per-tenant timezone & idempotent rules |
| `WhatsAppIntegration`, `WhatsAppConsent`, `WhatsAppSuppression` | `FirebaseIntegration`, `NotificationConsent`, `NotificationPreference`, `NotificationSuppression` | Consents auto-backfilled on startup |
| `WhatsAppMessages`, `WhatsAppTemplates`, `WhatsAppCampaigns` | `NotificationMessages`, `NotificationTemplates`, `NotificationCampaigns` | Historical `WhatsApp*` tables preserved intact in DB |
| `frontend/lib/features/whatsapp/*` | `frontend/lib/features/notifications/*` & `frontend/lib/features/member_portal/*` | Removed old UI views; `/whatsapp` route redirects to `/notifications` |

---

## 2. Database Upgrade & Historical Record Preservation

- **Zero Destructive Drops**: Historical tables (`WhatsAppMessages`, `WhatsAppTemplates`, `WhatsAppCampaigns`, `WhatsAppCampaignRecipients`, `WhatsAppIntegrations`, `WhatsAppTriggerRules`, `WhatsAppConsents`, `WhatsAppSuppressions`, `ScheduledMessages`, `WhatsAppWebhookLogs`) remain intact in `ApplicationDbContext`.
- **Automatic Non-Destructive Schema Upgrade (`NotificationSchemaMigrator.cs`)**:
  - Automatically adds `Users.MemberId` and creates all 11 new FCM notification tables (`FirebaseIntegrations`, `MemberDevices`, `NotificationTemplates`, `NotificationMessages`, `NotificationCampaigns`, `NotificationCampaignRecipients`, `NotificationAutomationRules`, `NotificationPreferences`, `NotificationConsents`, `NotificationSuppressions`, `NotificationDeliveryAttempts`) for both **SQLite** and **PostgreSQL** databases on startup.
- **Automatic Backfill (`DbInitializer.EnsureNotificationHubBackfillAndDefaultsAsync`)**:
  - Seeds 10 standard application-managed templates across all 10 categories.
  - Seeds 8 automated workflows (`DailyWorkoutReminder` 06:00, `WorkoutSessionReminder` 30m prior, `MembershipExpiry` 7/3/0d, `PaymentConfirmation`, `NewMemberWelcome`, `InactivityAlert` 5d, `WeeklyFitnessSummary`, `TrainerAssignment`).
  - Migrates existing member opt-in/opt-out states from `WhatsAppConsents` to `NotificationConsents` and `NotificationPreferences`.
  - Records count of preserved historical messages inside `FirebaseIntegration.LegacyWhatsAppMessagesArchived`.
  - Seeds demo Member App user (`member@titanfit.com` / `Member123!`) on `titan-fitness` for testing.

---

## 3. Rollout Steps for Existing Deployments

1. Deploy updated `GimXSoft.Api` and `frontend/build/web`.
2. Supply Firebase Admin SDK credentials (`Firebase:ServiceAccountCredentials`, `Firebase:ProjectId`) and Web Push VAPID keys via environment variables or `.env`.
3. Restart `GimXSoft.Api` — `NotificationSchemaMigrator` and `DbInitializer` upgrade existing SQLite/PostgreSQL schemas automatically on boot.
4. Guide gym members to sign in to the GIMXSOFT Member Companion (`/login` -> `/member`) and click **Enable Push Notifications** to register their Android, iOS, or Web FCM device tokens.
