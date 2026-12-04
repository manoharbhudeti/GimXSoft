# GIMXSOFT CRM — Firebase Notification & Engagement Architecture

> **Feature Branding**: GIMXSOFT CRM — Notification & Engagement Hub  
> **Messaging Engine**: Firebase Cloud Messaging (FCM) via `FirebaseAdmin` SDK (3.7.1) & Flutter `firebase_core` / `firebase_messaging`  
> **Databases**: SQLite (Development) & PostgreSQL (Production) via Entity Framework Core 8  

---

## 1. Architectural Shift: WhatsApp Cloud API → Firebase Cloud Messaging (FCM)

Unlike WhatsApp Business Cloud API, **FCM is a device-push delivery channel — not a phone-number SMS/chat substitute**:

- Notifications are delivered exclusively to **registered member devices** (`Android`, `iOS`, `Web` push subscriptions) authenticated into GIMXSOFT's Member Companion Experience (`UserRole.Member`).
- **Telemetry Accuracy**: GIMXSOFT tracks explicit states (`Queued`, `Processing`, `AcceptedByFCM`, `Failed`, `RetryScheduled`, `InvalidToken`, `Cancelled`). It never fabricates external WhatsApp-style `Delivered` or `Read` receipts. Member opens inside the app update `ReadInAppAtUtc` explicitly via `POST /api/notifications/{id}/mark-read`.

---

## 2. Multi-Tenant & Member Security Model

1. **JWT Claims Derivation (`TenantResolutionMiddleware.cs`, `TokenService.cs`)**
   - Validated JWTs carry `tenant_id`, optional `branch_id`, `sub` (`UserId`), `role`, and `member_id` (populated server-side when `Role == UserRole.Member`).
   - Unauthenticated `X-Tenant-Id` / `MemberId` values are ignored. Members can only access `/api/member-portal/*` and `/api/notifications/devices*`, `preferences`, `consent`, `history` scoped strictly to their JWT `member_id`.
   - Staff CRM endpoints under `/api/notifications/*` (`send`, `templates`, `campaigns`, `automation-rules`, `analytics/*`, `config`) reject `UserRole.Member` with `403 Forbidden`.
2. **Credential Isolation**
   - `Firebase:ServiceAccountCredentials` (JSON or file path) and `GOOGLE_APPLICATION_CREDENTIALS` remain backend-only and are never returned to clients.
   - `GET /api/notifications/client-config` returns ONLY public Firebase Web SDK configuration (`ProjectId`, `WebVapidKey`, `ApiKey`, `AppId`, `MessagingSenderId`, `AuthDomain`, `StorageBucket`) plus `isConfigured` readiness.
   - Raw `FcmToken` strings are redacted (`MaskToken` -> `abc123...xyz789`) before returning `MemberDeviceDto` responses or logging.

---

## 3. Data Model (11 New Tenant-Scoped Entities)

All entities enforce EF Core Global Query Filters (`e.TenantId == _tenantService.TenantId`):

1. `FirebaseIntegration` — Tenant Firebase configuration metadata, platform readiness booleans, default timezone, and `LegacyWhatsAppMessagesArchived` count.
2. `MemberDevice` — `(TenantId, MemberId, DeviceIdentifier)` unique index; tracks `FcmToken`, `Platform` (`Android`, `iOS`, `Web`), `IsActive`, `NotificationPermissionGranted`, `LastTokenRefreshAt`, `LastSeenAt`, `InvalidatedAt`, `InvalidationReason`.
3. `NotificationTemplate` — Application-managed templates (`NotificationTemplateCategory`: 10 categories) with safe placeholder whitelist (`{{MemberName}}`, `{{GymName}}`, `{{WorkoutName}}`, `{{TrainerName}}`, `{{MembershipPlan}}`, `{{ExpiryDate}}`, `{{Amount}}`, `{{DaysRemaining}}`) and XSS/deep-link sanitization.
4. `NotificationMessage` — Per-device notification dispatch record with `IdempotencyKey` unique index `(TenantId, IdempotencyKey)`, retry counters, `NextRetryAtUtc`, `FcmMessageId`, and `ReadInAppAtUtc`.
5. `NotificationCampaign` — Targeted broadcast campaign across 10 CRM segments (`AllActiveMembers`, `ExpiringIn7Days`, `ExpiringIn3Days`, `ExpiredMemberships`, `NewMembersLast14Days`, `PendingPaymentDues`, `WithoutAttendance5Days`, `WithoutAttendance7Days`, `WithAssignedWorkouts`, `Custom`).
6. `NotificationCampaignRecipient` — Per-member/device campaign execution ledger supporting `Pause`, `Resume` (retrying only eligible failures), and `Cancel`.
7. `NotificationAutomationRule` — Configurable tenant/branch automation rules covering all 8 gym workflows with timezone conversion (`TimeZoneId`).
8. `NotificationPreference` — Category toggles (`PushEnabled`, `WorkoutRemindersEnabled`, `MembershipAlertsEnabled`, `PaymentReceiptsEnabled`, `PromotionalCampaignsEnabled`, `FitnessProgressEnabled`, `TrainerUpdatesEnabled`) & quiet hours.
9. `NotificationConsent` — Explicit opt-in/revocation consent log (`HasConsented`, `ConsentSource`, `AllowedCategoriesJson`).
10. `NotificationSuppression` — Active member opt-out/suppression enforcement preventing dispatch.
11. `NotificationDeliveryAttempt` — Immutable per-attempt FCM diagnostic audit log (`FcmErrorCode`, `HttpStatusCode`, `FailureReason`).

---

## 4. Background Automation & Batch Delivery Engine

- **Service**: `NotificationSchedulerBackgroundService` (`BackgroundService`, 20-second polling cycle with graceful shutdown).
- **Tenant Safety**: Uses a fresh DI scope per cycle and iterates active tenants independently, evaluating each tenant's rules against its own `TimeZoneId`.
- **Workflows**:
  - `DailyWorkoutReminder`: 06:00 AM local time for active scheduled workouts.
  - `WorkoutSessionReminder`: 30 minutes prior to `MemberWorkoutSchedule.ScheduledDeliveryTime`.
  - `MembershipExpiry`: 7 days, 3 days, and 0 days prior to `MemberSubscription.EndDate`.
  - `PaymentConfirmation`: Triggered synchronously with idempotency on `PaymentsController.CollectPayment`.
  - `NewMemberWelcome`: Triggered on `MembersController.CreateMember`.
  - `TrainerAssignment`: Triggered when `AssignedTrainerId` is set or changed on `MembersController`.
  - `InactivityAlert`: Members without `AttendanceRecord` for 5 consecutive days (throttled per threshold).
  - `WeeklyFitnessSummary`: Sundays at 19:00 local time summarizing attendance & workout completions.
- **FCM Batching & Retries**: Multicast batches are chunked at max `500` tokens per request. Transient FCM errors (`Unavailable`, `Internal`, `QuotaExceeded`) enter `RetryScheduled` with exponential backoff (`2m -> 10m -> 30m`, max 3 attempts). Permanent token errors (`Unregistered`, `SenderIdMismatch`, `InvalidArgument`) set `InvalidToken` and immediately mark `MemberDevice.IsActive = false`.
