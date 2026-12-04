# GIMXSOFT — Notification & Member Portal API Documentation

Base URL: `/api/notifications` and `/api/member-portal`  
Error Format: **RFC 9457 Problem Details** (`application/problem+json`) with correlation IDs.

---

## 1. Firebase Client & Tenant Configuration

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/api/notifications/client-config` | Anonymous / Auth | Returns public Firebase Web SDK configuration (`projectId`, `webVapidKey`, `apiKey`, `appId`, `messagingSenderId`, `authDomain`, `storageBucket`, `isConfigured`). Never returns private keys. |
| `GET` | `/api/notifications/config` | Staff JWT | Returns tenant `FirebaseIntegrationDto` including `backendCredentialsConfigured` and `legacyWhatsAppMessagesArchived`. |
| `PUT` | `/api/notifications/config` | Staff JWT | Updates public Firebase config, platform flags, timezone, or global enablement. |

---

## 2. Member Device Registration

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/api/notifications/devices/register` | JWT (Member/Staff) | Registers or refreshes `MemberDevice` (`Android`, `iOS`, `Web`). For `Role=Member`, `MemberId` is derived strictly from JWT `member_id` claim. Returns `MaskedToken`. |
| `PUT` | `/api/notifications/devices/token` | JWT (Member/Staff) | Handles FCM token refresh via `DeviceIdentifier` or `OldFcmToken`. |
| `GET` | `/api/notifications/devices` | JWT (Member/Staff) | Lists registered devices (`Member` sees only own devices; `Staff` sees tenant devices). Raw tokens are masked. |
| `DELETE` | `/api/notifications/devices/{id}` | JWT (Member/Staff) | Deregisters device on logout or user revocation (`IsActive = false`). |

---

## 3. Individual Notifications & History

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/api/notifications/send` | Staff JWT | Sends or schedules a push notification (`Idempotency-Key` supported, checks consent/preferences/suppression). |
| `POST` | `/api/notifications/test` | JWT (Member/Staff) | Sends an immediate test push to a registered member device. |
| `GET` | `/api/notifications/history` | JWT (Member/Staff) | Paginated history filterable by `memberId`, `status`, `category`. `Member` role restricted to self. |
| `GET` | `/api/notifications/{id}` | JWT (Member/Staff) | Gets single notification details with ownership verification. |
| `POST` | `/api/notifications/{id}/mark-read` | JWT (Member/Staff) | Records in-app read acknowledgment (`ReadInAppAtUtc`) when opened in Member App. |

### Gym Quick Workflow Endpoints (Staff JWT)
- `POST /api/notifications/gym/share-workout`
- `POST /api/notifications/gym/send-bmi-report`
- `POST /api/notifications/gym/send-expiry-reminder`
- `POST /api/notifications/gym/share-catalog`

---

## 4. Application-Managed Templates

- `GET /api/notifications/templates`
- `GET /api/notifications/templates/{id}`
- `POST /api/notifications/templates` *(validates placeholders & blocks HTML/scripts/unsafe URLs)*
- `PUT /api/notifications/templates/{id}`
- `DELETE /api/notifications/templates/{id}`
- `POST /api/notifications/templates/{id}/duplicate`
- `POST /api/notifications/templates/{id}/preview`

---

## 5. Campaigns & Audience Segmentation (Staff JWT)

- `GET /api/notifications/campaigns/preview-audience?segment=...`
- `GET /api/notifications/campaigns`
- `GET /api/notifications/campaigns/{id}`
- `POST /api/notifications/campaigns` *(processes immediately in 500-token chunks or schedules)*
- `POST /api/notifications/campaigns/{id}/schedule`
- `POST /api/notifications/campaigns/{id}/pause`
- `POST /api/notifications/campaigns/{id}/resume` *(retries eligible failed/retry recipients only)*
- `POST /api/notifications/campaigns/{id}/cancel`

Supported segments: `AllActiveMembers`, `ExpiringIn7Days`, `ExpiringIn3Days`, `ExpiredMemberships`, `NewMembersLast14Days`, `PendingPaymentDues`, `WithoutAttendance5Days`, `WithoutAttendance7Days`, `WithAssignedWorkouts`, `Custom`.

---

## 6. Automation Rules (Staff JWT)

- `GET /api/notifications/automation-rules`
- `POST /api/notifications/automation-rules`
- `PUT /api/notifications/automation-rules/{id}`
- `DELETE /api/notifications/automation-rules/{id}`
- `POST /api/notifications/automation-rules/{id}/toggle`
- `GET /api/notifications/automation-rules/{id}/executions`

---

## 7. Preferences, Consent & Analytics

- `GET /api/notifications/preferences` / `PUT /api/notifications/preferences`
- `POST /api/notifications/consent` *(records consent or revocation + updates active suppression)*
- `GET /api/notifications/analytics/overview`
- `GET /api/notifications/analytics/daily-trends?days=7`
- `GET /api/notifications/analytics/failures`

---

## 8. Authenticated Member Companion Endpoints (`/api/member-portal`)

All endpoints strictly require valid `member_id` claim derived from JWT:
- `GET /api/member-portal/overview`
- `GET /api/member-portal/workouts`
- `GET /api/member-portal/workouts/{id}` *(returns `403 Forbid` if workout belongs to another member)*
- `GET /api/member-portal/membership`
- `GET /api/member-portal/payments`
- `GET /api/member-portal/progress`
- `POST /api/auth/activate-member-portal` *(allows verified gym member to create Member App credentials)*

---

## 9. SignalR Real-Time Hub (`/hubs/notifications`)

- Requires valid JWT Bearer authentication (`[Authorize]`; supports `?access_token=` for WebSockets).
- Automatically joins `Tenant_{tenantId}` and (for members) `Member_{tenantId}_{memberId}` exclusively from JWT claims.
