class FirebaseClientConfigModel {
  final bool isConfigured;
  final String projectId;
  final String webVapidKey;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String authDomain;
  final String storageBucket;

  const FirebaseClientConfigModel({
    this.isConfigured = false,
    this.projectId = '',
    this.webVapidKey = '',
    this.apiKey = '',
    this.appId = '',
    this.messagingSenderId = '',
    this.authDomain = '',
    this.storageBucket = '',
  });

  factory FirebaseClientConfigModel.fromJson(Map<String, dynamic> json) => FirebaseClientConfigModel(
        isConfigured: json['isConfigured'] == true,
        projectId: json['projectId']?.toString() ?? '',
        webVapidKey: json['webVapidKey']?.toString() ?? '',
        apiKey: json['apiKey']?.toString() ?? '',
        appId: json['appId']?.toString() ?? '',
        messagingSenderId: json['messagingSenderId']?.toString() ?? '',
        authDomain: json['authDomain']?.toString() ?? '',
        storageBucket: json['storageBucket']?.toString() ?? '',
      );
}

class FirebaseIntegrationModel {
  final String id;
  final String projectId;
  final String webVapidKey;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String authDomain;
  final String storageBucket;
  final bool androidConfigured;
  final bool iosConfigured;
  final bool webPushConfigured;
  final String defaultTimeZoneId;
  final bool isEnabled;
  final bool backendCredentialsConfigured;
  final String healthStatus;
  final int legacyWhatsAppMessagesArchived;
  final DateTime? lastSyncedAtUtc;

  const FirebaseIntegrationModel({
    required this.id,
    this.projectId = '',
    this.webVapidKey = '',
    this.apiKey = '',
    this.appId = '',
    this.messagingSenderId = '',
    this.authDomain = '',
    this.storageBucket = '',
    this.androidConfigured = false,
    this.iosConfigured = false,
    this.webPushConfigured = false,
    this.defaultTimeZoneId = 'Asia/Kolkata',
    this.isEnabled = true,
    this.backendCredentialsConfigured = false,
    this.healthStatus = 'AWAITING_CREDENTIALS',
    this.legacyWhatsAppMessagesArchived = 0,
    this.lastSyncedAtUtc,
  });

  factory FirebaseIntegrationModel.fromJson(Map<String, dynamic> json) => FirebaseIntegrationModel(
        id: json['id']?.toString() ?? '',
        projectId: json['projectId']?.toString() ?? '',
        webVapidKey: json['webVapidKey']?.toString() ?? '',
        apiKey: json['apiKey']?.toString() ?? '',
        appId: json['appId']?.toString() ?? '',
        messagingSenderId: json['messagingSenderId']?.toString() ?? '',
        authDomain: json['authDomain']?.toString() ?? '',
        storageBucket: json['storageBucket']?.toString() ?? '',
        androidConfigured: json['androidConfigured'] == true,
        iosConfigured: json['iosConfigured'] == true,
        webPushConfigured: json['webPushConfigured'] == true,
        defaultTimeZoneId: json['defaultTimeZoneId']?.toString() ?? 'Asia/Kolkata',
        isEnabled: json['isEnabled'] != false,
        backendCredentialsConfigured: json['backendCredentialsConfigured'] == true,
        healthStatus: json['healthStatus']?.toString() ?? 'AWAITING_CREDENTIALS',
        legacyWhatsAppMessagesArchived: (json['legacyWhatsAppMessagesArchived'] as num?)?.toInt() ?? 0,
        lastSyncedAtUtc: json['lastSyncedAtUtc'] != null ? DateTime.tryParse(json['lastSyncedAtUtc'].toString()) : null,
      );
}

class MemberDeviceModel {
  final String id;
  final String memberId;
  final String memberName;
  final String maskedToken;
  final String platform;
  final String deviceIdentifier;
  final String? deviceLabel;
  final String? appVersion;
  final bool isActive;
  final bool notificationPermissionGranted;
  final DateTime lastTokenRefreshAt;
  final DateTime lastSeenAt;
  final DateTime? invalidatedAt;
  final String? invalidationReason;

  const MemberDeviceModel({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.maskedToken,
    required this.platform,
    required this.deviceIdentifier,
    this.deviceLabel,
    this.appVersion,
    required this.isActive,
    required this.notificationPermissionGranted,
    required this.lastTokenRefreshAt,
    required this.lastSeenAt,
    this.invalidatedAt,
    this.invalidationReason,
  });

  factory MemberDeviceModel.fromJson(Map<String, dynamic> json) => MemberDeviceModel(
        id: json['id']?.toString() ?? '',
        memberId: json['memberId']?.toString() ?? '',
        memberName: json['memberName']?.toString() ?? 'Member',
        maskedToken: json['maskedToken']?.toString() ?? '***',
        platform: json['platform']?.toString() ?? 'Web',
        deviceIdentifier: json['deviceIdentifier']?.toString() ?? '',
        deviceLabel: json['deviceLabel']?.toString(),
        appVersion: json['appVersion']?.toString(),
        isActive: json['isActive'] == true,
        notificationPermissionGranted: json['notificationPermissionGranted'] == true,
        lastTokenRefreshAt: DateTime.tryParse(json['lastTokenRefreshAt']?.toString() ?? '') ?? DateTime.now(),
        lastSeenAt: DateTime.tryParse(json['lastSeenAt']?.toString() ?? '') ?? DateTime.now(),
        invalidatedAt: json['invalidatedAt'] != null ? DateTime.tryParse(json['invalidatedAt'].toString()) : null,
        invalidationReason: json['invalidationReason']?.toString(),
      );
}

class NotificationMessageModel {
  final String id;
  final String memberId;
  final String memberName;
  final String? devicePlatform;
  final String? templateCode;
  final String category;
  final String title;
  final String body;
  final String? imageUrl;
  final String? deepLink;
  final String status;
  final String? fcmMessageId;
  final String? failureReason;
  final String? errorCode;
  final int retryCount;
  final bool isTest;
  final DateTime? sentAtUtc;
  final DateTime? acceptedAtUtc;
  final DateTime? readInAppAtUtc;
  final DateTime createdAtUtc;

  const NotificationMessageModel({
    required this.id,
    required this.memberId,
    required this.memberName,
    this.devicePlatform,
    this.templateCode,
    required this.category,
    required this.title,
    required this.body,
    this.imageUrl,
    this.deepLink,
    required this.status,
    this.fcmMessageId,
    this.failureReason,
    this.errorCode,
    required this.retryCount,
    required this.isTest,
    this.sentAtUtc,
    this.acceptedAtUtc,
    this.readInAppAtUtc,
    required this.createdAtUtc,
  });

  bool get isAccepted => status == 'AcceptedByFCM';
  bool get isFailed => status == 'Failed' || status == 'InvalidToken';

  factory NotificationMessageModel.fromJson(Map<String, dynamic> json) => NotificationMessageModel(
        id: json['id']?.toString() ?? '',
        memberId: json['memberId']?.toString() ?? '',
        memberName: json['memberName']?.toString() ?? 'Member',
        devicePlatform: json['devicePlatform']?.toString(),
        templateCode: json['templateCode']?.toString(),
        category: json['category']?.toString() ?? 'CustomNotification',
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString(),
        deepLink: json['deepLink']?.toString(),
        status: json['status']?.toString() ?? 'Queued',
        fcmMessageId: json['fcmMessageId']?.toString(),
        failureReason: json['failureReason']?.toString(),
        errorCode: json['errorCode']?.toString(),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        isTest: json['isTest'] == true,
        sentAtUtc: json['sentAtUtc'] != null ? DateTime.tryParse(json['sentAtUtc'].toString()) : null,
        acceptedAtUtc: json['acceptedAtUtc'] != null ? DateTime.tryParse(json['acceptedAtUtc'].toString()) : null,
        readInAppAtUtc: json['readInAppAtUtc'] != null ? DateTime.tryParse(json['readInAppAtUtc'].toString()) : null,
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? '') ?? DateTime.now(),
      );
}

class NotificationTemplateModel {
  final String id;
  final String templateName;
  final String templateCode;
  final String category;
  final String notificationTitle;
  final String notificationBody;
  final String? imageUrl;
  final String? deepLink;
  final List<String> variables;
  final bool isActive;
  final String createdByName;
  final DateTime createdAt;

  const NotificationTemplateModel({
    required this.id,
    required this.templateName,
    required this.templateCode,
    required this.category,
    required this.notificationTitle,
    required this.notificationBody,
    this.imageUrl,
    this.deepLink,
    required this.variables,
    required this.isActive,
    required this.createdByName,
    required this.createdAt,
  });

  factory NotificationTemplateModel.fromJson(Map<String, dynamic> json) => NotificationTemplateModel(
        id: json['id']?.toString() ?? '',
        templateName: json['templateName']?.toString() ?? '',
        templateCode: json['templateCode']?.toString() ?? '',
        category: json['category']?.toString() ?? 'CustomNotification',
        notificationTitle: json['notificationTitle']?.toString() ?? '',
        notificationBody: json['notificationBody']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString(),
        deepLink: json['deepLink']?.toString(),
        variables: (json['variables'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        isActive: json['isActive'] != false,
        createdByName: json['createdByName']?.toString() ?? 'System',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
      );
}

class NotificationCampaignModel {
  final String id;
  final String name;
  final String? description;
  final String audienceSegment;
  final String? templateCode;
  final String title;
  final String body;
  final String? deepLink;
  final String status;
  final DateTime? scheduledAtUtc;
  final int totalRecipients;
  final int targetedDevicesCount;
  final int queuedCount;
  final int acceptedByFcmCount;
  final int failedCount;
  final int invalidTokenCount;
  final int retryScheduledCount;
  final int suppressedCount;
  final DateTime createdAtUtc;

  const NotificationCampaignModel({
    required this.id,
    required this.name,
    this.description,
    required this.audienceSegment,
    this.templateCode,
    required this.title,
    required this.body,
    this.deepLink,
    required this.status,
    this.scheduledAtUtc,
    required this.totalRecipients,
    required this.targetedDevicesCount,
    required this.queuedCount,
    required this.acceptedByFcmCount,
    required this.failedCount,
    required this.invalidTokenCount,
    required this.retryScheduledCount,
    required this.suppressedCount,
    required this.createdAtUtc,
  });

  factory NotificationCampaignModel.fromJson(Map<String, dynamic> json) => NotificationCampaignModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString(),
        audienceSegment: json['audienceSegment']?.toString() ?? 'AllActiveMembers',
        templateCode: json['templateCode']?.toString(),
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        deepLink: json['deepLink']?.toString(),
        status: json['status']?.toString() ?? 'Draft',
        scheduledAtUtc: json['scheduledAtUtc'] != null ? DateTime.tryParse(json['scheduledAtUtc'].toString()) : null,
        totalRecipients: (json['totalRecipients'] as num?)?.toInt() ?? 0,
        targetedDevicesCount: (json['targetedDevicesCount'] as num?)?.toInt() ?? 0,
        queuedCount: (json['queuedCount'] as num?)?.toInt() ?? 0,
        acceptedByFcmCount: (json['acceptedByFcmCount'] as num?)?.toInt() ?? 0,
        failedCount: (json['failedCount'] as num?)?.toInt() ?? 0,
        invalidTokenCount: (json['invalidTokenCount'] as num?)?.toInt() ?? 0,
        retryScheduledCount: (json['retryScheduledCount'] as num?)?.toInt() ?? 0,
        suppressedCount: (json['suppressedCount'] as num?)?.toInt() ?? 0,
        createdAtUtc: DateTime.tryParse(json['createdAtUtc']?.toString() ?? '') ?? DateTime.now(),
      );
}

class NotificationAudiencePreviewModel {
  final String segment;
  final int matchedMembersCount;
  final int eligibleDevicesCount;
  final int excludedOptOutOrNoDeviceCount;

  const NotificationAudiencePreviewModel({
    required this.segment,
    required this.matchedMembersCount,
    required this.eligibleDevicesCount,
    required this.excludedOptOutOrNoDeviceCount,
  });

  factory NotificationAudiencePreviewModel.fromJson(Map<String, dynamic> json) => NotificationAudiencePreviewModel(
        segment: json['segment']?.toString() ?? '',
        matchedMembersCount: (json['matchedMembersCount'] as num?)?.toInt() ?? 0,
        eligibleDevicesCount: (json['eligibleDevicesCount'] as num?)?.toInt() ?? 0,
        excludedOptOutOrNoDeviceCount: (json['excludedOptOutOrNoDeviceCount'] as num?)?.toInt() ?? 0,
      );
}

class NotificationAutomationRuleModel {
  final String id;
  final String name;
  final String workflowType;
  final String? templateCode;
  final bool isEnabled;
  final String scheduleExpression;
  final String timeZoneId;
  final DateTime? lastExecutedAtUtc;
  final int totalExecutions;
  final int acceptedDispatches;
  final int failedDispatches;

  const NotificationAutomationRuleModel({
    required this.id,
    required this.name,
    required this.workflowType,
    this.templateCode,
    required this.isEnabled,
    required this.scheduleExpression,
    required this.timeZoneId,
    this.lastExecutedAtUtc,
    required this.totalExecutions,
    required this.acceptedDispatches,
    required this.failedDispatches,
  });

  factory NotificationAutomationRuleModel.fromJson(Map<String, dynamic> json) => NotificationAutomationRuleModel(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        workflowType: json['workflowType']?.toString() ?? '',
        templateCode: json['templateCode']?.toString(),
        isEnabled: json['isEnabled'] == true,
        scheduleExpression: json['scheduleExpression']?.toString() ?? '',
        timeZoneId: json['timeZoneId']?.toString() ?? 'Asia/Kolkata',
        lastExecutedAtUtc: json['lastExecutedAtUtc'] != null ? DateTime.tryParse(json['lastExecutedAtUtc'].toString()) : null,
        totalExecutions: (json['totalExecutions'] as num?)?.toInt() ?? 0,
        acceptedDispatches: (json['acceptedDispatches'] as num?)?.toInt() ?? 0,
        failedDispatches: (json['failedDispatches'] as num?)?.toInt() ?? 0,
      );
}

class NotificationPreferenceModel {
  final String memberId;
  final bool pushEnabled;
  final bool workoutRemindersEnabled;
  final bool membershipAlertsEnabled;
  final bool paymentReceiptsEnabled;
  final bool promotionalCampaignsEnabled;
  final bool fitnessProgressEnabled;
  final bool trainerUpdatesEnabled;
  final bool hasConsented;
  final bool isSuppressed;

  const NotificationPreferenceModel({
    required this.memberId,
    this.pushEnabled = true,
    this.workoutRemindersEnabled = true,
    this.membershipAlertsEnabled = true,
    this.paymentReceiptsEnabled = true,
    this.promotionalCampaignsEnabled = true,
    this.fitnessProgressEnabled = true,
    this.trainerUpdatesEnabled = true,
    this.hasConsented = true,
    this.isSuppressed = false,
  });

  factory NotificationPreferenceModel.fromJson(Map<String, dynamic> json) => NotificationPreferenceModel(
        memberId: json['memberId']?.toString() ?? '',
        pushEnabled: json['pushEnabled'] != false,
        workoutRemindersEnabled: json['workoutRemindersEnabled'] != false,
        membershipAlertsEnabled: json['membershipAlertsEnabled'] != false,
        paymentReceiptsEnabled: json['paymentReceiptsEnabled'] != false,
        promotionalCampaignsEnabled: json['promotionalCampaignsEnabled'] != false,
        fitnessProgressEnabled: json['fitnessProgressEnabled'] != false,
        trainerUpdatesEnabled: json['trainerUpdatesEnabled'] != false,
        hasConsented: json['hasConsented'] != false,
        isSuppressed: json['isSuppressed'] == true,
      );
}

class NotificationOverviewAnalyticsModel {
  final int totalNotificationsSent;
  final int acceptedByFcmCount;
  final int failedCount;
  final int queuedCount;
  final int retryScheduledCount;
  final int invalidTokenCount;
  final int cancelledCount;
  final int activeRegisteredDevices;
  final int androidDevices;
  final int iosDevices;
  final int webDevices;
  final int activeCampaigns;
  final int scheduledNotifications;
  final int disabledPreferencesCount;
  final double fcmAcceptanceRatePercentage;
  final Map<String, int> categoryBreakdown;

  const NotificationOverviewAnalyticsModel({
    this.totalNotificationsSent = 0,
    this.acceptedByFcmCount = 0,
    this.failedCount = 0,
    this.queuedCount = 0,
    this.retryScheduledCount = 0,
    this.invalidTokenCount = 0,
    this.cancelledCount = 0,
    this.activeRegisteredDevices = 0,
    this.androidDevices = 0,
    this.iosDevices = 0,
    this.webDevices = 0,
    this.activeCampaigns = 0,
    this.scheduledNotifications = 0,
    this.disabledPreferencesCount = 0,
    this.fcmAcceptanceRatePercentage = 0.0,
    this.categoryBreakdown = const {},
  });

  factory NotificationOverviewAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final rawMap = json['categoryBreakdown'] as Map? ?? const {};
    return NotificationOverviewAnalyticsModel(
      totalNotificationsSent: (json['totalNotificationsSent'] as num?)?.toInt() ?? 0,
      acceptedByFcmCount: (json['acceptedByFcmCount'] as num?)?.toInt() ?? 0,
      failedCount: (json['failedCount'] as num?)?.toInt() ?? 0,
      queuedCount: (json['queuedCount'] as num?)?.toInt() ?? 0,
      retryScheduledCount: (json['retryScheduledCount'] as num?)?.toInt() ?? 0,
      invalidTokenCount: (json['invalidTokenCount'] as num?)?.toInt() ?? 0,
      cancelledCount: (json['cancelledCount'] as num?)?.toInt() ?? 0,
      activeRegisteredDevices: (json['activeRegisteredDevices'] as num?)?.toInt() ?? 0,
      androidDevices: (json['androidDevices'] as num?)?.toInt() ?? 0,
      iosDevices: (json['iosDevices'] as num?)?.toInt() ?? 0,
      webDevices: (json['webDevices'] as num?)?.toInt() ?? 0,
      activeCampaigns: (json['activeCampaigns'] as num?)?.toInt() ?? 0,
      scheduledNotifications: (json['scheduledNotifications'] as num?)?.toInt() ?? 0,
      disabledPreferencesCount: (json['disabledPreferencesCount'] as num?)?.toInt() ?? 0,
      fcmAcceptanceRatePercentage: (json['fcmAcceptanceRatePercentage'] as num?)?.toDouble() ?? 0.0,
      categoryBreakdown: rawMap.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0)),
    );
  }
}

class NotificationDailyTrendModel {
  final String dateLabel;
  final int acceptedByFcm;
  final int failed;
  final int invalidToken;
  final int queued;

  const NotificationDailyTrendModel({
    required this.dateLabel,
    required this.acceptedByFcm,
    required this.failed,
    required this.invalidToken,
    required this.queued,
  });

  factory NotificationDailyTrendModel.fromJson(Map<String, dynamic> json) => NotificationDailyTrendModel(
        dateLabel: json['dateLabel']?.toString() ?? '',
        acceptedByFcm: (json['acceptedByFcm'] as num?)?.toInt() ?? 0,
        failed: (json['failed'] as num?)?.toInt() ?? 0,
        invalidToken: (json['invalidToken'] as num?)?.toInt() ?? 0,
        queued: (json['queued'] as num?)?.toInt() ?? 0,
      );
}

class NotificationFailureDiagnosticModel {
  final String notificationId;
  final String memberName;
  final String category;
  final String status;
  final String? errorCode;
  final String? failureReason;
  final int retryCount;
  final DateTime occurredAtUtc;

  const NotificationFailureDiagnosticModel({
    required this.notificationId,
    required this.memberName,
    required this.category,
    required this.status,
    this.errorCode,
    this.failureReason,
    required this.retryCount,
    required this.occurredAtUtc,
  });

  factory NotificationFailureDiagnosticModel.fromJson(Map<String, dynamic> json) => NotificationFailureDiagnosticModel(
        notificationId: json['notificationId']?.toString() ?? '',
        memberName: json['memberName']?.toString() ?? 'Member',
        category: json['category']?.toString() ?? '',
        status: json['status']?.toString() ?? 'Failed',
        errorCode: json['errorCode']?.toString(),
        failureReason: json['failureReason']?.toString(),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        occurredAtUtc: DateTime.tryParse(json['occurredAtUtc']?.toString() ?? '') ?? DateTime.now(),
      );
}
