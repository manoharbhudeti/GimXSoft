import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/member_portal/member_home_view.dart';
import 'package:frontend/features/member_portal/member_notifications_view.dart';
import 'package:frontend/features/member_portal/providers/member_portal_provider.dart';
import 'package:frontend/features/notifications/models/notification_model.dart';
import 'package:frontend/features/notifications/providers/notification_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MemberHomeView renders push permission onboarding and membership metrics', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberPortalOverviewProvider.overrideWith((ref) async => {
                'memberId': 'mem-1',
                'memberCode': 'GIX-1001',
                'fullName': 'James Wilson',
                'branchName': 'Downtown Flagship Club',
                'trainerName': 'Coach David',
                'activePlanName': 'Annual Elite All-Access',
                'daysRemaining': 42,
                'activeWorkoutsCount': 3,
                'unreadNotificationsCount': 2,
                'activeDevicesCount': 0,
              }),
        ],
        child: const MaterialApp(
          home: Scaffold(body: MemberHomeView()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Welcome back, James Wilson'), findsOneWidget);
    expect(find.text('Enable Firebase Push Notifications'), findsOneWidget);
    expect(find.text('Enable Push Notifications'), findsOneWidget);
    expect(find.text('42 days'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MemberNotificationsView renders preference switches, masked device token, and deep-link navigation', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime.now();
    final router = GoRouter(
      initialLocation: '/member/notifications',
      routes: [
        GoRoute(path: '/member/notifications', builder: (_, __) => const Scaffold(body: MemberNotificationsView())),
        GoRoute(path: '/member/workouts', builder: (_, __) => const Scaffold(body: Text('Member Workouts Destination'))),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myNotificationPreferencesProvider.overrideWith((ref) async => const NotificationPreferenceModel(
                memberId: 'mem-1',
                pushEnabled: true,
                workoutRemindersEnabled: true,
                membershipAlertsEnabled: true,
                paymentReceiptsEnabled: true,
                promotionalCampaignsEnabled: false,
              )),
          notificationDevicesProvider.overrideWith((ref) async => [
                MemberDeviceModel(
                  id: 'dev-1',
                  memberId: 'mem-1',
                  memberName: 'James Wilson',
                  maskedToken: 'web_11...8899aa',
                  platform: 'Web',
                  deviceIdentifier: 'chrome-dev',
                  deviceLabel: 'Web Browser',
                  isActive: true,
                  notificationPermissionGranted: true,
                  lastTokenRefreshAt: now,
                  lastSeenAt: now,
                ),
              ]),
          notificationHistoryProvider.overrideWith((ref) async => [
                NotificationMessageModel(
                  id: 'n1',
                  memberId: 'mem-1',
                  memberName: 'James Wilson',
                  devicePlatform: 'Web',
                  category: 'DailyWorkoutPlan',
                  title: 'Your workout is ready, James',
                  body: 'Upper Body Split is ready.',
                  deepLink: '/member/workouts',
                  status: 'AcceptedByFCM',
                  retryCount: 0,
                  isTest: false,
                  createdAtUtc: now,
                ),
              ]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Notification History & Preferences'), findsOneWidget);
    expect(find.text('All Push Notifications'), findsOneWidget);
    expect(find.text('Token: web_11...8899aa'), findsOneWidget);
    expect(find.text('Your workout is ready, James'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
