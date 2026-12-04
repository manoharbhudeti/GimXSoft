# GIMXSOFT — Firebase Cloud Messaging Setup Guide

Follow this guide to connect your live Firebase project to GIMXSOFT CRM across Backend (.NET), Web, Android, and iOS.

> **Important Security Rule**: Never commit `service-account*.json`, `google-services.json`, `GoogleService-Info.plist`, or `.env` files to Git. `.gitignore` already excludes them.

---

## 1. Create a Firebase Project

1. Open [Firebase Console](https://console.firebase.google.com/) and create (or select) your project (e.g., `gimxsoft-prod`).
2. Enable **Cloud Messaging (FCM API v1)** under Project Settings → Cloud Messaging.

---

## 2. Backend Configuration (Firebase Admin SDK)

1. In Firebase Console → **Project Settings → Service Accounts**, click **Generate new private key** to download the Admin JSON file.
2. Provide credentials to `GimXSoft.Api` via environment variables or `.env` (never committed):
   - `Firebase__ProjectId=your-firebase-project-id`
   - `Firebase__ServiceAccountCredentials=/secure/path/firebase-adminsdk.json` *(or inline JSON string)*
3. If `Firebase:ServiceAccountCredentials` is not configured, `IFcmSender` honestly reports `FIREBASE_NOT_CONFIGURED` (`HealthStatus = AWAITING_CREDENTIALS`) instead of faking delivery.

---

## 3. Web Push Configuration (Service Worker + VAPID)

1. In Firebase Console → **Project Settings → Cloud Messaging → Web Push certificates**, generate a **Key pair (VAPID public key)**.
2. Register a Web App in Firebase Console and copy `apiKey`, `appId`, `messagingSenderId`, `authDomain`, `storageBucket`, and `projectId`.
3. Save these **public** fields either via:
   - Environment variables (`Firebase__WebVapidKey`, `Firebase__WebApiKey`, `Firebase__WebAppId`, `Firebase__MessagingSenderId`, `Firebase__AuthDomain`, `Firebase__StorageBucket`), OR
   - Staff UI → **Notification Hub → Firebase Settings**.
4. Requirements for Web Push in browsers:
   - Serve over **HTTPS** in production (or `http://localhost` for local development).
   - Ensure `/firebase-messaging-sw.js` is served from root (`frontend/web/firebase-messaging-sw.js` is already wired in `index.html`).
   - Browser notification permission must be granted by the logged-in member in `/member` or `/member/notifications`.

---

## 4. Android Setup (`frontend/android/`)

1. Register an Android App in Firebase Console with package name **`com.gimxsoft.gimxsoft`**.
2. Download `google-services.json` and place it at:
   - `frontend/android/app/google-services.json` *(a reference shape exists at `google-services.json.template`)*.
3. Already configured in `frontend/android/`:
   - `settings.gradle.kts` includes `com.google.gms.google-services` (`4.4.2`).
   - `app/build.gradle.kts` automatically applies the `google-services` plugin whenever `google-services.json` is present.
   - `AndroidManifest.xml` includes `POST_NOTIFICATIONS` (Android 13+ runtime permission), `INTERNET`, default channel `gimxsoft_alerts`, and `FLUTTER_NOTIFICATION_CLICK`.

---

## 5. iOS Setup (`frontend/ios/`)

1. Register an iOS App in Firebase Console with bundle ID `com.gimxsoft.gimxsoft`.
2. Download `GoogleService-Info.plist` into `frontend/ios/Runner/GoogleService-Info.plist` *(template provided at `GoogleService-Info.plist.template`)*.
3. Upload your **APNs Authentication Key (.p8)** in Firebase Console → Project Settings → Cloud Messaging → Apple app configuration.
4. Enable **Push Notifications** and **Background Modes → Remote notifications** capabilities in Xcode (`Info.plist` already contains `UIBackgroundModes: [fetch, remote-notification]` and `FirebaseAppDelegateProxyEnabled = true`).

---

## 6. Remaining Platform Verification Checklist

Before declaring mobile/web push ready in production:
- [ ] Configure real `Firebase:ServiceAccountCredentials` + Web SDK keys in environment.
- [ ] Run backend and confirm `GET /api/notifications/config` returns `"healthStatus": "READY"`.
- [ ] Test Member Web Push token registration on `https://<domain>` or `http://localhost:3000`.
- [ ] Build Android APK/AppBundle (`flutter build apk`) with real `google-services.json` and verify real FCM receipt on a physical Android device.
- [ ] Build iOS IPA on macOS/Xcode with real `GoogleService-Info.plist` and APNs key and verify real push receipt on a physical iOS device.
