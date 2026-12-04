import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/landing/landing_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LandingView renders clean Stitch hero, telemetry preview, and removes Zeus/Demo/Simulator', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LandingView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 1. Verify Stitch Top Bar, WhatsApp number, and Hero Headlines
    expect(find.text('GimXSoft'), findsWidgets);
    expect(find.text('Smarter gym operations.\nExact member telemetry.'), findsOneWidget);
    expect(find.textContaining('ekametechnologie@gmail.com'), findsWidgets);
    expect(find.textContaining('83743 86604'), findsWidgets);
    expect(find.text('Start 1-month free (₹0)'), findsOneWidget);
    expect(find.text('Sign in to workspace'), findsOneWidget);

    // 2. Verify Live Operations Console Preview Card replaces Zeus artwork
    expect(find.text('Downtown Flagship'), findsWidgets);
    expect(find.text('Turnstile #01 • Live Telemetry'), findsOneWidget);
    expect(find.text('42 / 120'), findsOneWidget);
    expect(find.text('₹24,850'), findsOneWidget);

    // 3. Verify legacy Zeus, Book Demo, and Live Simulator demo clutter are completely removed
    expect(find.byWidgetPredicate((w) => w.runtimeType.toString().contains('Interactive3DStage')), findsNothing);
    expect(find.text('Book Demo'), findsNothing);
    expect(find.text('Live Simulator'), findsNothing);
    expect(find.text('Live interactive console'), findsNothing);
    expect(find.text('Tap Member RFID / Scan QR'), findsNothing);
  });

  testWidgets('Core modules, multi-branch, and pricing sections render 1-month free trial then ₹2,000', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LandingView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Scroll down to pricing section
    final pricingHeading = find.text('1-Month Free Trial, Then ₹2,000 Only');
    await tester.scrollUntilVisible(
      pricingHeading,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Verify pricing heading, badge, and features
    expect(pricingHeading, findsOneWidget);
    expect(find.text('TRY 1 MONTH FREE'), findsOneWidget);
    expect(find.text('₹2,000'), findsWidgets);
    expect(find.text('1-Month 100% Free Trial with full unrestricted access'), findsOneWidget);
    expect(find.text('Firebase Cloud Messaging Hub for member Android, iOS & Web push'), findsOneWidget);
    expect(find.text('Turnstile RFID & QR attendance integration (99.98% uptime)'), findsOneWidget);
    expect(find.text('7-Day workout splits, biometrics & BMI tracking'), findsOneWidget);
    expect(find.text('Automated UPI QR payments & GST tax invoice PDFs'), findsOneWidget);
    expect(find.text('Start 1-month free trial (₹0 today)'), findsOneWidget);
    expect(find.text('Connect on WhatsApp (+91 83743 86604)'), findsOneWidget);
  });

  testWidgets('LandingView guarantees zero-risk pillars and opens trial registration modal when GoRouter is absent', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LandingView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Verify 4 Zero-Risk Pillars
    expect(find.text('₹0 today'), findsOneWidget);
    expect(find.text('30-day free billing'), findsOneWidget);
    expect(find.text('Cancel'), findsWidgets);
    expect(find.text('Anytime, no lock-in'), findsOneWidget);

    // Tap CTA to trigger fallback trial dialog
    final trialBtn = find.text('Start 1-month free (₹0)');
    await tester.tap(trialBtn);
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Start 1-Month Free Trial'), findsOneWidget);
    expect(find.text('Claim 1-Month Free (₹0)'), findsOneWidget);
    expect(find.text('Gym / Fitness Club Name'), findsOneWidget);
    expect(find.text('Already an existing admin or customer? Sign in →'), findsOneWidget);
  });

  testWidgets('LandingView renders cleanly on mobile 390x844 with zero overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LandingView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('GimXSoft'), findsWidgets);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Free trial'), findsOneWidget);
    expect(find.text('Smarter gym operations.\nExact member telemetry.'), findsOneWidget);
  });
}
