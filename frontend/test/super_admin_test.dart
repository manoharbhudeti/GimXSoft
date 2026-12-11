import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/core/api/api_client.dart';
import 'package:frontend/core/router/app_router.dart';
import 'package:frontend/features/auth/login_view.dart';
import 'package:frontend/features/super_admin/providers/super_admin_provider.dart';
import 'package:frontend/features/super_admin/super_admin_models.dart';
import 'package:frontend/features/super_admin/super_admin_view.dart';

SuperAdminOverviewData _sampleOverview() => SuperAdminOverviewData.fromJson({
      'kpis': {
        'onboardedAdmins': 128,
        'newThisMonth': 9,
        'paidCount': 112,
        'trialCount': 16,
        'totalActiveUsers': 14820,
        'onFloorNow': 1412,
        'totalBranches': 184,
        'platformMrr': 348000,
        'mrrGrowthPct': 14.2,
        'trialConversionPct': 68.4,
        'uptimePct': 99.98,
        'messages24h': 42910,
        'liveFloorSessions': 1412,
        'dailyActiveCoaches': 618,
        'workoutSplitsUpdatedToday': 342,
        'checkIns24h': 19405,
        'autoPayCollectionPct': 96.4,
      },
      'tenants': [
        {
          'id': '11111111-1111-1111-1111-111111111111',
          'adminCode': 'ADM-101',
          'initials': 'MB',
          'adminName': 'Manohar Bhudeti',
          'gymName': 'Titan Fitness Club',
          'slug': 'titan-fitness',
          'planTier': 'Enterprise',
          'activeUsers': 1420,
          'branchesUsed': 6,
          'maxBranches': 10,
          'mrr': 12000,
          'status': 'Active',
          'isActive': true,
          'email': 'manohar@titanfit.in',
          'phone': '+91 98201 44120',
          'onboardedDate': '2025-04-12',
          'pushGatewayStatus': 'FCM Live',
          'gatewaysOnline': '6 Gateways Online',
        },
        {
          'id': '22222222-2222-2222-2222-222222222222',
          'adminCode': 'ADM-102',
          'initials': 'RK',
          'adminName': 'Rohan Kulkarni',
          'gymName': 'Iron Forge Studio',
          'slug': 'iron-forge',
          'planTier': 'Pro (₹2,000)',
          'activeUsers': 385,
          'branchesUsed': 1,
          'maxBranches': 3,
          'mrr': 2000,
          'status': 'Active',
          'isActive': true,
          'email': 'rohan@ironforge.in',
          'phone': '+91 98452 11890',
          'onboardedDate': '2026-01-19',
          'pushGatewayStatus': 'FCM Sandbox',
          'gatewaysOnline': '1 Gateway Online',
        },
      ],
      'topConcurrencyTenants': [
        {
          'tenantId': '11111111-1111-1111-1111-111111111111',
          'gymName': 'Titan Fitness Club',
          'branchesUsed': 6,
          'activeUsers': 1420,
          'occupancyPercent': 100.0,
        },
      ],
      'invoices': [
        {
          'id': 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
          'tenantId': '11111111-1111-1111-1111-111111111111',
          'invoiceNumber': 'SAAS-9041',
          'tenantAndAdmin': 'Titan Fitness Club • Manohar Bhudeti',
          'channel': 'NEFT / Corporate',
          'amountInclGst': 14160,
          'status': 'Settled',
          'createdAtUtc': '2026-12-01T10:00:00Z',
        },
        {
          'id': 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
          'tenantId': '22222222-2222-2222-2222-222222222222',
          'invoiceNumber': 'SAAS-9043',
          'tenantAndAdmin': 'Apex Barbell • Kabir Sharma',
          'channel': 'Razorpay Card',
          'amountInclGst': 2360,
          'status': 'Past Due',
          'createdAtUtc': '2026-12-01T10:00:00Z',
        },
      ],
      'revenueGrowth': [
        {'label': 'Sep', 'revenue': 191400, 'barRatio': 0.55},
        {'label': 'Oct', 'revenue': 243600, 'barRatio': 0.70},
        {'label': 'Nov', 'revenue': 295800, 'barRatio': 0.85},
        {'label': 'Dec', 'revenue': 348000, 'barRatio': 1.0},
      ],
      'healthChecks': [
        {'serviceName': 'SQLite Multi-Tenant Store', 'metricText': '4ms • Healthy', 'isHealthy': true},
        {'serviceName': 'Firebase Cloud Messaging Engine', 'metricText': 'Ready (Sandbox Mode)', 'isHealthy': true},
      ],
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LoginView defaults to Gym Admin and accepts superadmin / pw without validation errors',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginView())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Default remains Gym Admin
    expect(find.text('admin@titanfit.com'), findsOneWidget);
    expect(find.text('Super Admin'), findsOneWidget);

    // Enter userid: superadmin & password: pw and validate form cleanly
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'superadmin');
    await tester.enterText(fields.at(1), 'pw');
    await tester.pump();

    final formState = tester.state<FormState>(find.byType(Form).first);
    expect(formState.validate(), isTrue);
    await tester.pump();

    expect(find.text('Please enter your email or user ID'), findsNothing);
    expect(find.text('Password required'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SuperAdminView renders HQ header, KPIs, row selection, all 4 tabs, and theme switch',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          superAdminOverviewProvider.overrideWith((ref) async => _sampleOverview()),
        ],
        child: const MaterialApp(home: SuperAdminView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Header & KPI Strip
    expect(find.text('GimXSoft HQ'), findsOneWidget);
    expect(find.text('SUPER ADMIN'), findsOneWidget);
    expect(find.text('Onboarded Admins'), findsOneWidget);
    expect(find.text('Platform MRR'), findsOneWidget);
    expect(find.text('₹3,48,000'), findsOneWidget);

    // Inspector updates when selecting second admin row
    await tester.tap(find.text('Rohan Kulkarni'));
    await tester.pump();
    expect(find.text('rohan@ironforge.in'), findsOneWidget);
    expect(find.text('Iron Forge Studio (ADM-102)'), findsOneWidget);

    // Switch through Active Users, SaaS Payments, Reports & Health tabs
    await tester.tap(find.text('Active Users').first);
    await tester.pump();
    expect(find.text('Live Floor Sessions (Now)'), findsOneWidget);

    await tester.tap(find.text('SaaS Payments'));
    await tester.pump();
    expect(find.text('Platform SaaS Billing & Settlements'), findsOneWidget);
    expect(find.text('Mark Settled'), findsOneWidget);

    await tester.tap(find.text('Reports & Health'));
    await tester.pump();
    expect(find.text('Revenue & Tenant Growth (Q4)'), findsOneWidget);
    expect(find.text('SQLite Multi-Tenant Store'), findsOneWidget);

    // Theme Switcher toggles Dark -> Light (Black Text)
    await tester.tap(find.text('Dark • Yellow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light (Black Text)'));
    await tester.pumpAndSettle();
    expect(find.text('Light • Black'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile viewport (375x812) renders LoginView with zero overflow', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginView())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Sign in to GimXSoft'), findsOneWidget);
    expect(find.text('Super Admin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile viewport (375x812) renders SuperAdminView across all 4 tabs and modal with zero overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          superAdminOverviewProvider.overrideWith((ref) async => _sampleOverview()),
        ],
        child: const MaterialApp(home: SuperAdminView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('GimXSoft HQ'), findsOneWidget);
    expect(find.text('Titan Fitness Club • titan-fitness'), findsOneWidget);

    // Verify all 4 tabs render stacked mobile layouts cleanly
    await tester.tap(find.text('Active Users').first);
    await tester.pump();
    expect(find.text('Live Floor Sessions (Now)'), findsOneWidget);

    await tester.tap(find.text('SaaS Payments').first);
    await tester.pump();
    expect(find.text('Mark Settled'), findsOneWidget);

    await tester.tap(find.text('Reports & Health').first);
    await tester.pump();
    expect(find.text('Revenue & Tenant Growth (Q4)'), findsOneWidget);

    // Open Onboard Modal on 375px phone
    await tester.tap(find.text('Onboard'));
    await tester.pumpAndSettle();
    expect(find.text('Onboard New Tenant Admin'), findsOneWidget);
    expect(find.text('Provision Tenant'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('End-to-end router flow: Login(superadmin/pw) -> /super-admin actions -> Sign Out -> /login',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeClient = ApiClient();
    final loggedPaths = <String>[];
    String tenantStatus = 'Active';
    bool tenantActive = true;

    fakeClient.dio.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest: (options, handler) {
          loggedPaths.add('${options.method} ${options.path}');
          if (options.path == '/auth/login') {
            final body = Map<String, dynamic>.from(options.data as Map);
            if (body['email'] == 'superadmin' && body['password'] == 'pw') {
              return handler.resolve(Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'accessToken': 'jwt-sa-token',
                  'refreshToken': 'ref-sa-token',
                  'expiresAt': '2030-01-01T00:00:00Z',
                  'user': {
                    'id': '00000000-0000-0000-0000-000000000001',
                    'tenantId': '00000000-0000-0000-0000-000000000099',
                    'fullName': 'GimXSoft HQ Super Admin',
                    'email': 'superadmin',
                    'role': 'SuperAdmin',
                    'isActive': true,
                  },
                  'tenant': {
                    'id': '00000000-0000-0000-0000-000000000099',
                    'name': 'GimXSoft HQ Control Plane',
                    'slug': 'gimxsoft-hq',
                    'subscriptionPlan': 'Platform Control',
                    'subscriptionStatus': 'Active',
                    'maxBranches': 999,
                    'maxMembers': 999999,
                  },
                  'branches': [],
                },
              ));
            }
            return handler.reject(DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 401,
                data: {'message': 'Invalid email or password.'},
              ),
              type: DioExceptionType.badResponse,
            ));
          }
          if (options.path == '/super-admin/overview') {
            return handler.resolve(Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'kpis': {
                  'onboardedAdmins': 1,
                  'newThisMonth': 1,
                  'paidCount': 1,
                  'trialCount': 0,
                  'totalActiveUsers': 9,
                  'onFloorNow': 2,
                  'totalBranches': 2,
                  'platformMrr': 12000,
                  'mrrGrowthPct': 14.2,
                  'trialConversionPct': 100.0,
                  'uptimePct': 99.98,
                  'messages24h': 4,
                  'liveFloorSessions': 2,
                  'dailyActiveCoaches': 4,
                  'workoutSplitsUpdatedToday': 1,
                  'checkIns24h': 5,
                  'autoPayCollectionPct': 100.0,
                },
                'tenants': [
                  {
                    'id': '11111111-1111-1111-1111-111111111111',
                    'adminCode': 'ADM-101',
                    'initials': 'AM',
                    'adminName': 'Alexander Morgan',
                    'gymName': 'Titan Fitness Club',
                    'slug': 'titan-fitness',
                    'planTier': 'Enterprise',
                    'activeUsers': 9,
                    'branchesUsed': 2,
                    'maxBranches': 10,
                    'mrr': 12000,
                    'status': tenantStatus,
                    'isActive': tenantActive,
                    'email': 'admin@titanfit.com',
                    'phone': '+91 98201 44120',
                    'onboardedDate': '2025-12-01',
                    'pushGatewayStatus': 'FCM Sandbox',
                    'gatewaysOnline': '2 Gateways Online',
                  },
                ],
                'topConcurrencyTenants': [
                  {
                    'tenantId': '11111111-1111-1111-1111-111111111111',
                    'gymName': 'Titan Fitness Club',
                    'branchesUsed': 2,
                    'activeUsers': 9,
                    'occupancyPercent': 100.0,
                  },
                ],
                'invoices': [],
                'revenueGrowth': [
                  {'label': 'Dec', 'revenue': 12000, 'barRatio': 1.0},
                ],
                'healthChecks': [
                  {'serviceName': 'SQLite Multi-Tenant Store', 'metricText': '2ms • Healthy', 'isHealthy': true},
                ],
              },
            ));
          }
          if (options.path.endsWith('/reset-key')) {
            return handler.resolve(Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'tenantId': '11111111-1111-1111-1111-111111111111',
                'adminEmail': 'admin@titanfit.com',
                'temporaryKey': 'GimX#4821',
                'message': 'Access key reset for admin@titanfit.com (Temp key: GimX#4821).',
              },
            ));
          }
          if (options.path.endsWith('/toggle-status')) {
            tenantActive = !tenantActive;
            tenantStatus = tenantActive ? 'Active' : 'Suspended';
            return handler.resolve(Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'tenantId': '11111111-1111-1111-1111-111111111111',
                'isActive': tenantActive,
                'status': tenantStatus,
                'message': 'Titan Fitness Club status updated to $tenantStatus.',
              },
            ));
          }
          if (options.path == '/branches') {
            return handler.resolve(Response(requestOptions: options, statusCode: 200, data: []));
          }
          return handler.next(options);
        },
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(fakeClient)],
        child: Consumer(
          builder: (context, ref, _) {
            final router = ref.watch(routerProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Navigate from Landing (/) -> Sign In (/login) via router
    final element = tester.element(find.byType(Consumer).first);
    ProviderScope.containerOf(element).read(routerProvider).go('/login');
    await tester.pumpAndSettle();

    expect(find.text('Sign in to GimXSoft'), findsOneWidget);

    // Log in using userid 'superadmin' and password 'pw'
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'superadmin');
    await tester.enterText(fields.at(1), 'pw');
    await tester.tap(find.text('Sign In to Workspace'));
    await tester.pumpAndSettle();

    // Redirected to Super Admin Command Center (appears in both table row & Inspector)
    expect(find.text('GimXSoft HQ'), findsOneWidget);
    expect(find.text('Alexander Morgan'), findsNWidgets(2));
    expect(loggedPaths, contains('POST /auth/login'));
    expect(loggedPaths, contains('GET /super-admin/overview'));

    // Click Reset Key -> toast appears
    await tester.tap(find.text('Reset Key'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GimX#4821'), findsOneWidget);

    // Click Suspend Tenant -> updates status badge and toggles label
    await tester.tap(find.text('Suspend Tenant'));
    await tester.pumpAndSettle();
    expect(find.text('Reactivate Tenant'), findsOneWidget);

    // Sign Out -> returns to /login cleanly
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to GimXSoft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
