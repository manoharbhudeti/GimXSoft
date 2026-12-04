import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_constants.dart';
import '../models/notification_model.dart';

class FcmRegistrationOutcome {
  final bool success;
  final String status; // Registered, PermissionDenied, ConfigurationMissing, Error
  final String message;
  final MemberDeviceModel? device;

  const FcmRegistrationOutcome({
    required this.success,
    required this.status,
    required this.message,
    this.device,
  });
}

@pragma('vm:entry-point')
Future<void> gimxsoftFirebaseBackgroundHandler(RemoteMessage message) async {
  // Background messages handled silently; tap deep-links are resolved on app resume via getInitialMessage / onMessageOpenedApp.
}

/// Manages Firebase Core &amp; Firebase Cloud Messaging initialization, notification permissions,
/// FCM registration token acquisition/refresh, foreground banners, and safe deep-link routing.
class FirebaseMessagingService {
  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;

  static String resolveCurrentPlatform() {
    if (kIsWeb) return 'Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.android:
        return 'Android';
      default:
        return 'Web';
    }
  }

  static Future<String> getOrCreateDeviceIdentifier() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('gimxsoft_device_identifier');
    if (id == null || id.isEmpty) {
      id = '${resolveCurrentPlatform().toLowerCase()}_${const Uuid().v4()}';
      await prefs.setString('gimxsoft_device_identifier', id);
    }
    return id;
  }

  /// Ensures Firebase app is initialized when platform/web config is available.
  /// Returns true if ready to obtain FCM tokens cleanly.
  static Future<(bool ready, FirebaseClientConfigModel? config, String? reason)> ensureInitialized(ApiClient apiClient) async {
    try {
      final res = await apiClient.dio.get(ApiConstants.notificationClientConfig);
      final config = FirebaseClientConfigModel.fromJson(Map<String, dynamic>.from(res.data as Map));

      if (Firebase.apps.isNotEmpty) {
        return (true, config, null);
      }

      if (kIsWeb) {
        if (!config.isConfigured) {
          return (
            false,
            config,
            'Firebase Web SDK configuration is not yet set in Notification Hub Settings (ProjectId, ApiKey, AppId, MessagingSenderId & WebVapidKey).'
          );
        }
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: config.apiKey,
            appId: config.appId,
            messagingSenderId: config.messagingSenderId,
            projectId: config.projectId,
            authDomain: config.authDomain.isNotEmpty ? config.authDomain : '${config.projectId}.firebaseapp.com',
            storageBucket: config.storageBucket.isNotEmpty ? config.storageBucket : '${config.projectId}.firebasestorage.app',
          ),
        );
        return (true, config, null);
      } else {
        // Android / iOS initialized via native google-services.json / GoogleService-Info.plist or passed options
        if (config.isConfigured && config.apiKey.isNotEmpty && config.appId.isNotEmpty) {
          await Firebase.initializeApp(
            options: FirebaseOptions(
              apiKey: config.apiKey,
              appId: config.appId,
              messagingSenderId: config.messagingSenderId,
              projectId: config.projectId,
            ),
          );
          return (true, config, null);
        }
        await Firebase.initializeApp();
        return (true, config, null);
      }
    } catch (e) {
      return (false, null, 'Firebase client initialization awaiting platform config ($e).');
    }
  }

  static Future<FcmRegistrationOutcome> requestPermissionAndRegister({
    required ApiClient apiClient,
    required void Function(String title, String body, String? deepLink) onForegroundNotification,
    required void Function(String deepLink) onDeepLinkOpened,
  }) async {
    final (ready, config, reason) = await ensureInitialized(apiClient);
    if (!ready) {
      return FcmRegistrationOutcome(
        success: false,
        status: 'ConfigurationMissing',
        message: reason ?? 'Firebase project configuration is missing.',
      );
    }

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return const FcmRegistrationOutcome(
          success: false,
          status: 'PermissionDenied',
          message: 'Push notification permission was denied by the browser or device settings.',
        );
      }

      if (kIsWeb && (config?.webVapidKey.isEmpty ?? true)) {
        return const FcmRegistrationOutcome(
          success: false,
          status: 'ConfigurationMissing',
          message: 'Firebase Web Push requires a valid Web VAPID Key in Firebase Settings.',
        );
      }

      final token = kIsWeb
          ? await messaging.getToken(vapidKey: config!.webVapidKey)
          : await messaging.getToken();

      if (token == null || token.trim().isEmpty) {
        return const FcmRegistrationOutcome(
          success: false,
          status: 'Error',
          message: 'Firebase returned an empty FCM registration token. Check browser service worker / HTTPS origin.',
        );
      }

      final deviceIdentifier = await getOrCreateDeviceIdentifier();
      final regRes = await apiClient.dio.post(
        ApiConstants.notificationDevicesRegister,
        data: {
          'fcmToken': token,
          'platform': resolveCurrentPlatform(),
          'deviceIdentifier': deviceIdentifier,
          'deviceLabel': kIsWeb ? 'Web Browser' : '${resolveCurrentPlatform()} Mobile App',
          'appVersion': '2.0.0',
          'notificationPermissionGranted': true,
        },
      );

      final device = MemberDeviceModel.fromJson(Map<String, dynamic>.from(regRes.data as Map));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('registered_device_id', device.id);

      _bindStreams(
        apiClient: apiClient,
        deviceIdentifier: deviceIdentifier,
        onForegroundNotification: onForegroundNotification,
        onDeepLinkOpened: onDeepLinkOpened,
      );

      return FcmRegistrationOutcome(
        success: true,
        status: 'Registered',
        message: 'Device registered with Firebase Cloud Messaging (${device.platform}).',
        device: device,
      );
    } catch (e) {
      return FcmRegistrationOutcome(
        success: false,
        status: 'Error',
        message: 'Unable to obtain FCM token: $e',
      );
    }
  }

  static void _bindStreams({
    required ApiClient apiClient,
    required String deviceIdentifier,
    required void Function(String title, String body, String? deepLink) onForegroundNotification,
    required void Function(String deepLink) onDeepLinkOpened,
  }) {
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      try {
        await apiClient.dio.put(
          ApiConstants.notificationDevicesToken,
          data: {
            'deviceIdentifier': deviceIdentifier,
            'newFcmToken': newToken,
            'notificationPermissionGranted': true,
          },
        );
      } catch (_) {}
    });

    _foregroundSub?.cancel();
    _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? message.data['title']?.toString() ?? 'GIMXSOFT Alert';
      final body = message.notification?.body ?? message.data['body']?.toString() ?? '';
      final deepLink = message.data['deepLink']?.toString();
      onForegroundNotification(title, body, deepLink);
    });

    _openedAppSub?.cancel();
    _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final link = message.data['deepLink']?.toString() ?? '/member/notifications';
      if (link.startsWith('/')) {
        onDeepLinkOpened(link);
      }
    });

    FirebaseMessaging.instance.getInitialMessage().then((initial) {
      if (initial != null) {
        final link = initial.data['deepLink']?.toString() ?? '/member/notifications';
        if (link.startsWith('/')) {
          onDeepLinkOpened(link);
        }
      }
    }).catchError((_) {});
  }
}
