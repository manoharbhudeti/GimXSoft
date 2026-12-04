import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/members/member_models.dart';
import 'package:frontend/features/members/members_provider.dart';
import 'package:frontend/features/notifications/models/notification_model.dart';
import 'package:frontend/features/notifications/notifications_view.dart';
import 'package:frontend/features/notifications/providers/notification_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  List<dynamic> buildOverrides() {
    final now = DateTime.now();
    return [
      firebaseIntegrationProvider.overrideWith((ref) async => const FirebaseIntegrationModel(
            id: 'int-1',
            projectId: 'gimxsoft-prod',
            backendCredentialsConfigured: true,
            healthStatus: 'READY',
            legacyWhatsAppMessagesArchived: 8,
            androidConfigured: true,
            webPushConfigured: true,
          )),
      notificationAnalyticsOverviewProvider.overrideWith((ref) async => const NotificationOverviewAnalyticsModel(
            totalNotificationsSent: 120,
            acceptedByFcmCount: 114,
            failedCount: 4,
            invalidTokenCount: 2,
            queuedCount: 5,
            activeRegisteredDevices: 86,
            androidDevices: 50,
            iosDevices: 20,
            webDevices: 16,
            activeCampaigns: 2,
            scheduledNotifications: 14,
            disabledPreferencesCount: 3,
            fcmAcceptanceRatePercentage: 95.0,
            categoryBreakdown: {'DailyWorkoutPlan': 60, 'PaymentConfirmation': 40, 'MembershipExpiry': 20},
          )),
      notificationDailyTrendsProvider.overrideWith((ref, days) async => [
            const NotificationDailyTrendModel(dateLabel: 'Dec 01', acceptedByFcm: 24, failed: 1, invalidToken: 0, queued: 2),
            const NotificationDailyTrendModel(dateLabel: 'Dec 02', acceptedByFcm: 36, failed: 0, invalidToken: 1, queued: 0),
          ]),
      notificationFailuresProvider.overrideWith((ref) async => [
            NotificationFailureDiagnosticModel(
              notificationId: 'n1',
              memberName: 'Marcus Vance',
              category: 'MembershipExpiry',
              status: 'InvalidToken',
              errorCode: 'UNREGISTERED',
              failureReason: 'Device FCM token unregistered',
              retryCount: 1,
              occurredAtUtc: now,
            ),
          ]),
      notificationDevicesProvider.overrideWith((ref) async => [
            MemberDeviceModel(
              id: 'dev-1',
              memberId: 'mem-1',
              memberName: 'Marcus Vance',
              maskedToken: 'fcm_ab...xyz999',
              platform: 'Android',
              deviceIdentifier: 'pixel-9-pro',
              deviceLabel: 'Pixel 9 Pro',
              isActive: true,
              notificationPermissionGranted: true,
              lastTokenRefreshAt: now,
              lastSeenAt: now,
            ),
          ]),
      notificationTemplatesProvider.overrideWith((ref) async => [
            NotificationTemplateModel(
              id: 'tpl-1',
              templateName: 'Daily Workout Plan',
              templateCode: 'daily_workout_plan',
              category: 'DailyWorkoutPlan',
              notificationTitle: 'Your workout is ready, {{MemberName}}',
              notificationBody: "Today's routine at {{GymName}} is {{WorkoutName}}.",
              deepLink: '/member/workouts',
              variables: const ['GymName', 'MemberName', 'WorkoutName'],
              isActive: true,
              createdByName: 'System',
              createdAt: now,
            ),
          ]),
      notificationCampaignsProvider.overrideWith((ref) async => [
            NotificationCampaignModel(
              id: 'camp-1',
              name: 'Weekend Mobility Boot Camp',
              audienceSegment: 'AllActiveMembers',
              title: 'Mobility Session Saturday',
              body: 'Join Coach Elena at 08:00 AM!',
              deepLink: '/member/workouts',
              status: 'Completed',
              totalRecipients: 40,
              targetedDevicesCount: 44,
              queuedCount: 0,
              acceptedByFcmCount: 42,
              failedCount: 1,
              invalidTokenCount: 1,
              retryScheduledCount: 0,
              suppressedCount: 0,
              createdAtUtc: now,
            ),
          ]),
      notificationAutomationRulesProvider.overrideWith((ref) async => [
            const NotificationAutomationRuleModel(
              id: 'rule-1',
              name: 'Daily Workout Reminder (06:00 AM)',
              workflowType: 'DailyWorkoutReminder',
              templateCode: 'daily_workout_plan',
              isEnabled: true,
              scheduleExpression: '06:00',
              timeZoneId: 'Asia/Kolkata',
              totalExecutions: 12,
              acceptedDispatches: 48,
              failedDispatches: 1,
            ),
          ]),
      notificationHistoryProvider.overrideWith((ref) async => [
            NotificationMessageModel(
              id: 'msg-1',
              memberId: 'mem-1',
              memberName: 'Marcus Vance',
              devicePlatform: 'Android',
              category: 'DailyWorkoutPlan',
              title: 'Your workout is ready, Marcus Vance',
              body: "Today's routine at Titan Fitness Club is Push Day.",
              deepLink: '/member/workouts',
              status: 'AcceptedByFCM',
              fcmMessageId: 'projects/gimxsoft/messages/999',
              retryCount: 0,
              isTest: false,
              createdAtUtc: now,
            ),
          ]),
      membersListProvider.overrideWith((ref) async => [
            MemberModel(
              id: 'mem-1',
              tenantId: 't1',
              branchId: 'b1',
              memberCode: 'GIX-1001',
              firstName: 'Marcus',
              lastName: 'Vance',
              fullName: 'Marcus Vance',
              email: 'marcus@titanfit.com',
              phone: '+91 98765 43210',
              address: '100 Main St',
              emergencyContactName: 'Elena Vance',
              emergencyContactPhone: '+91 98765 00001',
              joiningDate: now,
              status: 'Active',
              currentPlanName: 'Annual Elite',
              createdAt: now,
            ),
          ]),
    ];
  }

  testWidgets('Notification Hub renders GIMXSOFT FCM analytics, honest delivery note, and all 7 tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides().cast(),
        child: const MaterialApp(
          home: Scaffold(body: NotificationsView()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('GIMXSOFT CRM — Notification & Engagement Hub'), findsOneWidget);
    expect(find.text('Total Notifications Sent'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Successful FCM Requests'), findsOneWidget);
    expect(find.text('114'), findsOneWidget);
    expect(find.text('Active Registered Devices'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.textContaining('FCM does not provide external OS-level read receipts'), findsOneWidget);

    // Switch through key tabs and verify rendering + zero overflow
    await tester.tap(find.text('Individual Push'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('LIVE MOBILE PUSH PREVIEW'), findsOneWidget);

    await tester.tap(find.text('Campaigns'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Weekend Mobility Boot Camp'), findsOneWidget);

    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Daily Workout Plan'), findsOneWidget);

    await tester.tap(find.text('Automation Rules'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Daily Workout Reminder (06:00 AM)'), findsOneWidget);

    await tester.tap(find.text('Devices'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.textContaining('fcm_ab...xyz999'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.textContaining('Marcus Vance • Your workout is ready'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
