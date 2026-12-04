import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/features/auth/login_view.dart';
import 'package:frontend/features/auth/signup_view.dart';
import 'package:frontend/features/dashboard/dashboard_models.dart';
import 'package:frontend/features/dashboard/dashboard_provider.dart';
import 'package:frontend/features/dashboard/dashboard_view.dart';
import 'package:frontend/features/landing/landing_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SignupView renders Trial & Org setup modes and auto-syncs tenant slug', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: SignupView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Trial mode fields
    expect(find.text('Start 1-Month Free Trial'), findsOneWidget);
    expect(find.text('1-Month Free Trial (₹0)'), findsOneWidget);
    expect(find.text('Full Org Setup'), findsOneWidget);
    expect(find.text('Gym / Fitness Club Name'), findsOneWidget);
    expect(find.text('Claim 1-Month Free Trial (₹0) →'), findsOneWidget);
    expect(find.text('Already an existing admin or customer? Sign in →'), findsOneWidget);

    // Enter gym name and switch to Full Org Setup
    await tester.enterText(find.byType(TextFormField).first, 'Iron Forge Gym');
    await tester.tap(find.text('Full Org Setup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Register Gym Organization'), findsOneWidget);
    expect(find.text('Tenant URL Slug'), findsOneWidget);
    expect(find.text('iron-forge-gym'), findsOneWidget);
    expect(find.text('Create Organization →'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('LoginView renders credentials form, demo accounts, and signup trigger', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sign in to GimXSoft'), findsOneWidget);
    expect(find.text('Sign In to Workspace'), findsOneWidget);
    expect(find.text('Gym Owner'), findsOneWidget);
    expect(find.text('Branch Manager'), findsOneWidget);
    expect(find.text('Reception Desk'), findsOneWidget);
    expect(find.text('Personal Trainer'), findsOneWidget);
    expect(find.text('New to GimXSoft? Start 1-Month Free Trial / Signup →'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('DashboardView renders Stitch Operations overview, 30D/90D/12M tabs, check-in, and operational cards', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final mockMetrics = DashboardMetricsModel(
      totalMembers: 450,
      activeMembers: 412,
      newMembersThisMonth: 18,
      expiredMembers: 12,
      monthlyRevenue: 18450,
      revenueGrowthPercentage: 14.2,
      pendingPayments: 640,
      todaysAttendance: 38,
      membershipRenewalRate: 91.4,
      notificationsSentToday: 48,
      notificationsAcceptanceRate: 98.4,
      monthlyRevenueChart: [
        MonthlyRevenueItem(month: 'Jun', revenue: 12000, count: 40),
        MonthlyRevenueItem(month: 'Jul', revenue: 14500, count: 45),
        MonthlyRevenueItem(month: 'Aug', revenue: 18450, count: 55),
      ],
      memberAcquisitionChart: const [],
      attendanceTrendsChart: [
        AttendanceTrendItem(dayOfWeek: 'Monday', checkIns: 72),
        AttendanceTrendItem(dayOfWeek: 'Tuesday', checkIns: 58),
        AttendanceTrendItem(dayOfWeek: 'Wednesday', checkIns: 76),
      ],
      membershipDistributionChart: const [],
      revenueByPlanChart: const [],
      upcomingExpirations: [
        UpcomingExpirationItem(
          memberId: 'm1',
          memberName: 'Priya Nair',
          planName: 'Quarterly Strength',
          expiryDate: DateTime.now().add(const Duration(days: 2)),
          daysRemaining: 2,
          phone: '+91 98765 00001',
        ),
      ],
      pendingFollowUps: const [],
      recentPayments: [
        RecentPaymentItem(
          id: 'p1',
          memberName: 'Aarav Mehta',
          invoiceNumber: 'INV-101',
          amount: 540,
          paymentMethod: 'UPI',
          date: DateTime.now(),
        ),
      ],
      recentActivities: [
        RecentActivityItem(
          title: 'Karthik Rao checked in',
          description: 'GMX-0891 • Annual Pro',
          category: 'Attendance',
          timestamp: DateTime.now(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardMetricsProvider.overrideWith((ref) async => mockMetrics),
        ],
        child: const MaterialApp(home: DashboardView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Operations overview'), findsOneWidget);
    expect(find.text('Add member'), findsOneWidget);
    expect(find.text('Scan check-in'), findsOneWidget);
    expect(find.text('Floor: 38 / 120 (31%)'), findsOneWidget);
    expect(find.text('Monthly revenue'), findsOneWidget);
    expect(find.text('30D'), findsOneWidget);
    expect(find.text('90D'), findsOneWidget);
    expect(find.text('12M'), findsOneWidget);
    expect(find.text('Live floor & check-in'), findsOneWidget);
    expect(find.text('Check in'), findsOneWidget);
    expect(find.text('Upcoming expirations'), findsOneWidget);
    expect(find.text('Priya Nair'), findsOneWidget);
    expect(find.text('Notify'), findsOneWidget);
    expect(find.text('Peak attendance days'), findsOneWidget);
    expect(find.text('Recent payments'), findsOneWidget);
    expect(find.text('Aarav Mehta'), findsOneWidget);
    expect(find.text('Live activity'), findsOneWidget);

    // Test interactive timeframe switcher
    await tester.tap(find.text('90D'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
  });

  testWidgets('Full button flow: Landing -> Signup -> Login -> Landing and Dashboard navigation buttons', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final mockMetrics = DashboardMetricsModel(
      totalMembers: 450,
      activeMembers: 412,
      newMembersThisMonth: 18,
      expiredMembers: 12,
      monthlyRevenue: 18450,
      revenueGrowthPercentage: 14.2,
      pendingPayments: 640,
      todaysAttendance: 38,
      membershipRenewalRate: 91.4,
      notificationsSentToday: 48,
      notificationsAcceptanceRate: 98.4,
      monthlyRevenueChart: [
        MonthlyRevenueItem(month: 'Jun', revenue: 12000, count: 40),
        MonthlyRevenueItem(month: 'Jul', revenue: 14500, count: 45),
      ],
      memberAcquisitionChart: const [],
      attendanceTrendsChart: [
        AttendanceTrendItem(dayOfWeek: 'Monday', checkIns: 72),
      ],
      membershipDistributionChart: const [],
      revenueByPlanChart: const [],
      upcomingExpirations: [
        UpcomingExpirationItem(
          memberId: 'm1',
          memberName: 'Priya Nair',
          planName: 'Quarterly Strength',
          expiryDate: DateTime.now().add(const Duration(days: 2)),
          daysRemaining: 2,
          phone: '+91 98765 00001',
        ),
      ],
      pendingFollowUps: const [],
      recentPayments: [
        RecentPaymentItem(
          id: 'p1',
          memberName: 'Aarav Mehta',
          invoiceNumber: 'INV-101',
          amount: 540,
          paymentMethod: 'UPI',
          date: DateTime.now(),
        ),
      ],
      recentActivities: const [],
    );

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, __) => const LandingView()),
        GoRoute(path: '/signup', builder: (_, __) => const SignupView()),
        GoRoute(path: '/login', builder: (_, __) => const LoginView()),
        GoRoute(path: '/dashboard', builder: (_, __) => const DashboardView()),
        GoRoute(path: '/members', builder: (_, __) => const Scaffold(body: Text('Members Screen'))),
        GoRoute(path: '/attendance', builder: (_, __) => const Scaffold(body: Text('Attendance Screen'))),
        GoRoute(path: '/notifications', builder: (_, __) => const Scaffold(body: Text('Notifications Screen'))),
        GoRoute(path: '/memberships', builder: (_, __) => const Scaffold(body: Text('Memberships Screen'))),
        GoRoute(path: '/payments', builder: (_, __) => const Scaffold(body: Text('Payments Screen'))),
        GoRoute(path: '/workout-scheduler', builder: (_, __) => const Scaffold(body: Text('Scheduler Screen'))),
        GoRoute(path: '/fitness-progress', builder: (_, __) => const Scaffold(body: Text('Progress Screen'))),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardMetricsProvider.overrideWith((ref) async => mockMetrics),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 1. Landing -> Click "Free trial" -> SignupView (/signup)
    await tester.tap(find.text('Free trial'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SignupView), findsOneWidget);

    // 2. Signup -> Click "Sign in" -> LoginView (/login)
    await tester.tap(find.descendant(of: find.byType(SignupView), matching: find.text('Sign in')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LoginView), findsOneWidget);

    // 3. Login -> Click "Free trial" -> SignupView (/signup)
    await tester.tap(find.descendant(of: find.byType(LoginView), matching: find.text('Free trial')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SignupView), findsOneWidget);

    // 4. Signup -> Click "Landing Page" -> LandingView (/)
    await tester.tap(find.descendant(of: find.byType(SignupView), matching: find.text('Landing Page')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LandingView), findsOneWidget);

    // 5. Navigate to Dashboard and verify action buttons route accurately
    router.go('/dashboard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DashboardView), findsOneWidget);

    final addMemberBtn = find.descendant(of: find.byType(DashboardView), matching: find.text('Add member'));
    await tester.ensureVisible(addMemberBtn);
    await tester.tap(addMemberBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Members Screen'), findsOneWidget);

    router.go('/dashboard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final scanBtn = find.descendant(of: find.byType(DashboardView), matching: find.text('Scan check-in'));
    await tester.ensureVisible(scanBtn);
    await tester.tap(scanBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Attendance Screen'), findsOneWidget);

    router.go('/dashboard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final notifyBtn = find.descendant(of: find.byType(DashboardView), matching: find.text('Notify'));
    await tester.ensureVisible(notifyBtn);
    await tester.tap(notifyBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Notifications Screen'), findsOneWidget);

    router.go('/dashboard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ledgerBtn = find.descendant(of: find.byType(DashboardView), matching: find.text('Open ledger'));
    await tester.ensureVisible(ledgerBtn);
    await tester.tap(ledgerBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Payments Screen'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
