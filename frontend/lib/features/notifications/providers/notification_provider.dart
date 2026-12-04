import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_constants.dart';
import '../../auth/auth_provider.dart';
import '../models/notification_model.dart';

final firebaseClientConfigProvider = FutureProvider<FirebaseClientConfigModel>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationClientConfig);
  return FirebaseClientConfigModel.fromJson(Map<String, dynamic>.from(res.data as Map));
});

final firebaseIntegrationProvider = FutureProvider<FirebaseIntegrationModel>((ref) async {
  ref.watch(authProvider.select((s) => s.selectedBranch?.id));
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationConfig);
  return FirebaseIntegrationModel.fromJson(Map<String, dynamic>.from(res.data as Map));
});

final notificationAnalyticsOverviewProvider = FutureProvider<NotificationOverviewAnalyticsModel>((ref) async {
  ref.watch(authProvider.select((s) => s.selectedBranch?.id));
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationAnalyticsOverview);
  return NotificationOverviewAnalyticsModel.fromJson(Map<String, dynamic>.from(res.data as Map));
});

final notificationDailyTrendsProvider = FutureProvider.family<List<NotificationDailyTrendModel>, int>((ref, days) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationAnalyticsTrends, queryParameters: {'days': days});
  return (res.data as List).map((e) => NotificationDailyTrendModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationFailuresProvider = FutureProvider<List<NotificationFailureDiagnosticModel>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationAnalyticsFailures);
  return (res.data as List).map((e) => NotificationFailureDiagnosticModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationDevicesProvider = FutureProvider<List<MemberDeviceModel>>((ref) async {
  ref.watch(authProvider.select((s) => s.selectedBranch?.id));
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationDevices);
  return (res.data as List).map((e) => MemberDeviceModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationHistoryProvider = FutureProvider<List<NotificationMessageModel>>((ref) async {
  ref.watch(authProvider.select((s) => s.selectedBranch?.id));
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationsHistory, queryParameters: {'page': 1, 'pageSize': 100});
  return (res.data as List).map((e) => NotificationMessageModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationTemplatesProvider = FutureProvider<List<NotificationTemplateModel>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationTemplates);
  return (res.data as List).map((e) => NotificationTemplateModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationCampaignsProvider = FutureProvider<List<NotificationCampaignModel>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationCampaigns);
  return (res.data as List).map((e) => NotificationCampaignModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final notificationAutomationRulesProvider = FutureProvider<List<NotificationAutomationRuleModel>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationAutomationRules);
  return (res.data as List).map((e) => NotificationAutomationRuleModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
});

final myNotificationPreferencesProvider = FutureProvider<NotificationPreferenceModel>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.notificationPreferences);
  return NotificationPreferenceModel.fromJson(Map<String, dynamic>.from(res.data as Map));
});

class NotificationActionService {
  final Ref _ref;
  const NotificationActionService(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  void _invalidateHubData() {
    _ref.invalidate(notificationAnalyticsOverviewProvider);
    _ref.invalidate(notificationDailyTrendsProvider);
    _ref.invalidate(notificationFailuresProvider);
    _ref.invalidate(notificationHistoryProvider);
    _ref.invalidate(notificationDevicesProvider);
    _ref.invalidate(notificationCampaignsProvider);
  }

  Future<Map<String, dynamic>> sendIndividual({
    required String memberId,
    required String title,
    required String body,
    String category = 'CustomNotification',
    String? templateId,
    String? templateCode,
    String? deepLink,
    DateTime? scheduledForUtc,
    Map<String, String>? variables,
  }) async {
    final res = await _api.dio.post(
      ApiConstants.notificationsSend,
      data: {
        'memberId': memberId,
        'templateId': templateId,
        'templateCode': templateCode,
        'category': category,
        'title': title,
        'body': body,
        'deepLink': deepLink,
        'variables': variables,
        'scheduledForUtc': scheduledForUtc?.toUtc().toIso8601String(),
        'idempotencyKey': 'ui_${const Uuid().v4()}',
      },
    );
    _invalidateHubData();
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> sendTestPush({
    String? memberId,
    String? deviceId,
    String? title,
    String? body,
  }) async {
    final res = await _api.dio.post(
      ApiConstants.notificationsTest,
      data: {
        'memberId': memberId,
        'deviceId': deviceId,
        'title': title,
        'body': body,
      },
    );
    _invalidateHubData();
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<NotificationAudiencePreviewModel> previewAudience(String segment) async {
    final res = await _api.dio.get(
      ApiConstants.notificationPreviewAudience,
      queryParameters: {'segment': segment},
    );
    return NotificationAudiencePreviewModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> createCampaign({
    required String name,
    String? description,
    required String audienceSegment,
    String? templateId,
    String? templateCode,
    required String title,
    required String body,
    String? deepLink,
    DateTime? scheduledAtUtc,
  }) async {
    await _api.dio.post(
      ApiConstants.notificationCampaigns,
      data: {
        'name': name,
        'description': description,
        'audienceSegment': audienceSegment,
        'templateId': templateId,
        'templateCode': templateCode,
        'title': title,
        'body': body,
        'deepLink': deepLink,
        'scheduledAtUtc': scheduledAtUtc?.toUtc().toIso8601String(),
        'idempotencyKey': 'camp_${const Uuid().v4()}',
      },
    );
    _invalidateHubData();
  }

  Future<void> campaignAction(String campaignId, String action) async {
    await _api.dio.post('${ApiConstants.notificationCampaigns}/$campaignId/$action');
    _ref.invalidate(notificationCampaignsProvider);
  }

  Future<void> createTemplate({
    required String templateName,
    required String templateCode,
    required String category,
    required String notificationTitle,
    required String notificationBody,
    String? deepLink,
    bool isActive = true,
  }) async {
    await _api.dio.post(
      ApiConstants.notificationTemplates,
      data: {
        'templateName': templateName,
        'templateCode': templateCode,
        'category': category,
        'notificationTitle': notificationTitle,
        'notificationBody': notificationBody,
        'deepLink': deepLink,
        'isActive': isActive,
      },
    );
    _ref.invalidate(notificationTemplatesProvider);
  }

  Future<void> updateTemplate(
    String id, {
    required String templateName,
    required String templateCode,
    required String category,
    required String notificationTitle,
    required String notificationBody,
    String? deepLink,
    required bool isActive,
  }) async {
    await _api.dio.put(
      '${ApiConstants.notificationTemplates}/$id',
      data: {
        'templateName': templateName,
        'templateCode': templateCode,
        'category': category,
        'notificationTitle': notificationTitle,
        'notificationBody': notificationBody,
        'deepLink': deepLink,
        'isActive': isActive,
      },
    );
    _ref.invalidate(notificationTemplatesProvider);
  }

  Future<void> duplicateTemplate(String id) async {
    await _api.dio.post('${ApiConstants.notificationTemplates}/$id/duplicate');
    _ref.invalidate(notificationTemplatesProvider);
  }

  Future<void> deleteTemplate(String id) async {
    await _api.dio.delete('${ApiConstants.notificationTemplates}/$id');
    _ref.invalidate(notificationTemplatesProvider);
  }

  Future<void> toggleAutomationRule(String id, bool isEnabled) async {
    await _api.dio.post(
      '${ApiConstants.notificationAutomationRules}/$id/toggle',
      data: {'isEnabled': isEnabled},
    );
    _ref.invalidate(notificationAutomationRulesProvider);
  }

  Future<void> createAutomationRule({
    required String name,
    required String workflowType,
    required String scheduleExpression,
    String timeZoneId = 'Asia/Kolkata',
    bool isEnabled = true,
  }) async {
    await _api.dio.post(
      ApiConstants.notificationAutomationRules,
      data: {
        'name': name,
        'workflowType': workflowType,
        'scheduleExpression': scheduleExpression,
        'timeZoneId': timeZoneId,
        'isEnabled': isEnabled,
      },
    );
    _ref.invalidate(notificationAutomationRulesProvider);
  }

  Future<void> deregisterDevice(String deviceId) async {
    await _api.dio.delete('${ApiConstants.notificationDevices}/$deviceId');
    _ref.invalidate(notificationDevicesProvider);
    _ref.invalidate(notificationAnalyticsOverviewProvider);
  }

  Future<void> updateFirebaseIntegration(Map<String, dynamic> payload) async {
    await _api.dio.put(ApiConstants.notificationConfig, data: payload);
    _ref.invalidate(firebaseIntegrationProvider);
    _ref.invalidate(firebaseClientConfigProvider);
  }

  Future<void> updatePreferences(Map<String, dynamic> payload) async {
    await _api.dio.put(ApiConstants.notificationPreferences, data: payload);
    _ref.invalidate(myNotificationPreferencesProvider);
  }

  Future<void> markNotificationRead(String id) async {
    await _api.dio.post('${ApiConstants.notificationsBase}/$id/mark-read');
    _ref.invalidate(notificationHistoryProvider);
  }

  Future<Map<String, dynamic>> shareWorkout(String memberId, String workoutTitle) async {
    final res = await _api.dio.post(
      ApiConstants.notificationShareWorkout,
      data: {'memberId': memberId, 'workoutTitle': workoutTitle},
    );
    _invalidateHubData();
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> sendExpiryReminder(String memberId, int daysRemaining, {String? planName}) async {
    final res = await _api.dio.post(
      ApiConstants.notificationSendExpiry,
      data: {'memberId': memberId, 'daysRemaining': daysRemaining, 'planName': planName},
    );
    _invalidateHubData();
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> sendBmiReport(String memberId, double? bmi, double? weightKg) async {
    final res = await _api.dio.post(
      ApiConstants.notificationSendBmi,
      data: {'memberId': memberId, 'bmi': bmi, 'weightKg': weightKg},
    );
    _invalidateHubData();
    return Map<String, dynamic>.from(res.data as Map);
  }
}

final notificationActionProvider = Provider<NotificationActionService>((ref) => NotificationActionService(ref));
