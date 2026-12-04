import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/theme/theme_customization_models.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/app_button.dart';
import '../auth/auth_provider.dart';

/// Clean Stitch Athletic Precision Landing Page for GimXSoft.
/// Flows directly to /signup (1-Month Free Trial) and /login (Sign in -> Dashboard).
/// Removes legacy Zeus artwork, Book Demo, and Live Simulator demo clutter.
class LandingView extends ConsumerStatefulWidget {
  const LandingView({super.key});

  @override
  ConsumerState<LandingView> createState() => _LandingViewState();
}

class _LandingViewState extends ConsumerState<LandingView> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _modulesKey = GlobalKey();
  final GlobalKey _branchesKey = GlobalKey();
  final GlobalKey _pricingKey = GlobalKey();

  void _scrollToKey(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: DesignTokens.easeOutStandard,
      );
    }
  }

  void _goToSignup(BuildContext context, bool isDark) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/signup');
    } else {
      _showTrialDialog(context, isDark);
    }
  }

  void _goToLogin(BuildContext context) {
    GoRouter.maybeOf(context)?.go('/login');
  }

  void _openWhatsApp() {
    final uri = Uri.parse(
      'https://wa.me/918374386604?text=Hi%2C+I%27m+interested+in+GimXSoft+for+my+gym',
    );
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showTrialDialog(BuildContext context, bool isDark) {
    final gymNameCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: 'Admin123!');
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    String? submitError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final palette = ref.read(selectedThemeProvider).palette;
          return AlertDialog(
            backgroundColor: palette.card(isDark),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              side: BorderSide(color: palette.border(isDark)),
            ),
            title: Row(
              children: [
                const Icon(Icons.card_giftcard_rounded, size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Start 1-Month Free Trial',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary(isDark),
                        ),
                      ),
                      const Text(
                        'Free billing for 30 days • Cancel anytime • ₹0 due today',
                        style: TextStyle(fontSize: 11, color: AppColors.success),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (submitError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                          ),
                          child: Text(submitError!, style: const TextStyle(fontSize: 11, color: AppColors.error)),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextFormField(
                        controller: gymNameCtrl,
                        decoration: const InputDecoration(labelText: 'Gym / Fitness Club Name', hintText: 'e.g. Iron Core Fitness'),
                        validator: (v) => v?.trim().isEmpty == true ? 'Gym name required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: 'Your Full Name', hintText: 'e.g. Vikram Malhotra'),
                        validator: (v) => v?.trim().isEmpty == true ? 'Name required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: emailCtrl,
                        decoration: const InputDecoration(labelText: 'Admin Work Email', hintText: 'vikram@ironcore.com'),
                        validator: (v) => v?.contains('@') != true ? 'Valid email required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Create Admin Password'),
                        validator: (v) => (v?.length ?? 0) < 6 ? 'Min 6 characters' : null,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            GoRouter.maybeOf(context)?.go('/login');
                          },
                          child: const Text(
                            'Already an existing admin or customer? Sign in →',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cancel', style: TextStyle(color: palette.textSecondary(isDark))),
              ),
              AppButton(
                text: isSubmitting ? 'Activating...' : 'Claim 1-Month Free (₹0)',
                icon: Icons.check_circle_outline_rounded,
                size: ButtonSize.sm,
                variant: ButtonVariant.primary,
                isLoading: isSubmitting,
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (formKey.currentState?.validate() ?? false) {
                          setDialogState(() {
                            isSubmitting = true;
                            submitError = null;
                          });
                          final ok = await ref.read(authProvider.notifier).registerTrial(
                                gymName: gymNameCtrl.text,
                                adminFullName: nameCtrl.text,
                                adminEmail: emailCtrl.text,
                                adminPassword: passCtrl.text,
                              );
                          if (ok && mounted) {
                            Navigator.of(ctx).pop();
                            GoRouter.maybeOf(context)?.go('/dashboard');
                          } else {
                            setDialogState(() {
                              isSubmitting = false;
                              submitError = ref.read(authProvider).errorMessage ?? 'Registration failed.';
                            });
                          }
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedTheme = ref.watch(selectedThemeProvider);
    final fontCombo = ref.watch(fontCombinationProvider);
    final palette = selectedTheme.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeNotifier = ref.watch(themeModeProvider.notifier);
    final authState = ref.watch(authProvider);
    final accentColor = palette.id == ThemePaletteId.wineAndSand ? const Color(0xFFF7F4EE) : palette.primary;

    return Scaffold(
      backgroundColor: palette.background(isDark),
      body: SafeArea(
        child: Column(
          children: [
            // Sticky Header Navbar (never overlaps content on mobile or desktop)
            _buildTopNav(context, palette, fontCombo, accentColor, isDark, themeNotifier, authState),

            // Scrollable Clean Stitch Content
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: DesignTokens.space32),

                    // Section 1: Asymmetric Split Hero + Live Operations Console Preview Card
                    _buildHeroSection(context, palette, fontCombo, accentColor, isDark, authState),

                    const SizedBox(height: DesignTokens.space48),

                    // Section 2: 4-Card Core Platform Modules
                    Container(
                      key: _modulesKey,
                      child: _buildCoreModulesSection(palette, fontCombo, accentColor, isDark),
                    ),

                    const SizedBox(height: DesignTokens.space48),

                    // Section 3: Multi-Branch Telemetry
                    Container(
                      key: _branchesKey,
                      child: _buildMultiBranchSection(palette, fontCombo, accentColor, isDark),
                    ),

                    const SizedBox(height: DesignTokens.space48),

                    // Section 4: Transparent SaaS Pricing
                    Container(
                      key: _pricingKey,
                      child: _buildPricingSection(context, palette, fontCombo, accentColor, isDark),
                    ),

                    const SizedBox(height: DesignTokens.space48),

                    // Section 5: Bottom CTA Banner
                    _buildCtaBanner(context, palette, fontCombo, accentColor, isDark),

                    const SizedBox(height: DesignTokens.space32),

                    // Section 6: Enterprise Footer
                    _buildFooter(context, palette, fontCombo, accentColor, isDark),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopNav(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
    ThemeModeNotifier themeNotifier,
    AuthState authState,
  ) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final isCompact = screenWidth < 520;
    final badgeTextColor = ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light
        ? const Color(0xFF0A0A0A)
        : Colors.white;

    return Container(
      height: 58,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? DesignTokens.space12 : DesignTokens.space24),
      decoration: BoxDecoration(
        color: palette.surface(isDark),
        border: Border(bottom: BorderSide(color: palette.border(isDark))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Row(
            children: [
              // Brand Mark
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    ),
                    child: Center(
                      child: Text(
                        'G',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: badgeTextColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'GimXSoft',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary(isDark),
                        ),
                      ),
                      if (!isCompact)
                        Text(
                          'GYM OPERATIONS OS',
                          style: fontCombo.bodyStyleBuilder(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            color: palette.textMuted(isDark),
                          ),
                        ),
                    ],
                  ),
                ],
              ),

              if (isDesktop)
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 24, right: 12),
                    child: Row(
                      children: [
                        _buildNavAnchor('Modules', () => _scrollToKey(_modulesKey), palette, fontCombo, isDark),
                        const SizedBox(width: 16),
                        _buildNavAnchor('Multi-branch', () => _scrollToKey(_branchesKey), palette, fontCombo, isDark),
                        const SizedBox(width: 16),
                        _buildNavAnchor('Pricing', () => _scrollToKey(_pricingKey), palette, fontCombo, isDark),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox(width: 8),

              Flexible(
                fit: isDesktop ? FlexFit.loose : FlexFit.tight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (screenWidth >= 1120) ...[
                        InkWell(
                          onTap: _openWhatsApp,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                              border: Border.all(color: AppColors.success.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.chat_bubble_rounded, size: 13, color: AppColors.success),
                                const SizedBox(width: 6),
                                Text(
                                  '+91 83743 86604',
                                  style: fontCombo.bodyStyleBuilder(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      IconButton(
                        tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                        icon: Icon(
                          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                          size: 18,
                          color: palette.textSecondary(isDark),
                        ),
                        splashRadius: 16,
                        onPressed: () => themeNotifier.toggle(),
                      ),
                      const SizedBox(width: 4),
                      if (!authState.isAuthenticated) ...[
                        AppButton(
                          text: 'Sign in',
                          size: ButtonSize.sm,
                          variant: ButtonVariant.secondary,
                          onPressed: () => _goToLogin(context),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: 'Free trial',
                          icon: isCompact ? null : Icons.rocket_launch_rounded,
                          size: ButtonSize.sm,
                          variant: ButtonVariant.primary,
                          onPressed: () => _goToSignup(context, isDark),
                        ),
                      ] else
                        AppButton(
                          text: 'Open Desk',
                          icon: Icons.dashboard_outlined,
                          size: ButtonSize.sm,
                          variant: ButtonVariant.primary,
                          onPressed: () => GoRouter.maybeOf(context)?.go('/dashboard'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavAnchor(
    String label,
    VoidCallback onTap,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    bool isDark,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: fontCombo.bodyStyleBuilder(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary(isDark),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
    AuthState authState,
  ) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 7,
                      child: _buildHeroLeft(context, palette, fontCombo, accentColor, isDark),
                    ),
                    const SizedBox(width: DesignTokens.space32),
                    Expanded(
                      flex: 5,
                      child: _buildHeroTelemetryPreviewCard(palette, fontCombo, accentColor, isDark),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroLeft(context, palette, fontCombo, accentColor, isDark),
                    const SizedBox(height: DesignTokens.space32),
                    _buildHeroTelemetryPreviewCard(palette, fontCombo, accentColor, isDark),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHeroLeft(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: palette.raised(isDark),
            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            border: Border.all(color: palette.border(isDark)),
          ),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle)),
              Text(
                'Titan Network: Online',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w600, color: palette.textPrimary(isDark)),
              ),
              Text(
                '• Athletic Club & Franchise OS',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textSecondary(isDark)),
              ),
            ],
          ),
        ),
        const SizedBox(height: DesignTokens.space20),

        // Main Headline
        Text(
          'Smarter gym operations.\nExact member telemetry.',
          style: fontCombo.headingStyleBuilder(
            fontSize: 38,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            height: 1.14,
            color: palette.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: DesignTokens.space16),

        // Body Copy
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Manage turnstile check-ins, Firebase push notifications for member apps, 7-day routine splits, and recurring UPI & GST billing. Start with a 1-month free trial, then ₹2,000 only.',
            style: fontCombo.bodyStyleBuilder(
              fontSize: 15,
              height: 1.5,
              color: palette.textSecondary(isDark),
            ),
          ),
        ),
        const SizedBox(height: DesignTokens.space24),

        // CTA Buttons (Flow directly to /signup, /login, and WhatsApp)
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            AppButton(
              text: 'Start 1-month free (₹0)',
              icon: Icons.rocket_launch_rounded,
              size: ButtonSize.lg,
              variant: ButtonVariant.primary,
              onPressed: () => _goToSignup(context, isDark),
            ),
            AppButton(
              text: 'Sign in to workspace',
              icon: Icons.login_rounded,
              size: ButtonSize.lg,
              variant: ButtonVariant.secondary,
              onPressed: () => _goToLogin(context),
            ),
            AppButton(
              text: 'WhatsApp: +91 83743 86604',
              icon: Icons.chat_bubble_rounded,
              size: ButtonSize.lg,
              variant: ButtonVariant.outline,
              onPressed: _openWhatsApp,
            ),
          ],
        ),
        const SizedBox(height: DesignTokens.space24),

        // 4 Zero-Risk Guarantee Pillars
        Container(
          padding: const EdgeInsets.only(top: DesignTokens.space16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.border(isDark))),
          ),
          child: Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              _buildHeroKpi('₹0 today', '30-day free billing', palette, fontCombo, isDark),
              _buildHeroKpi('₹2,000', 'Flat after trial', palette, fontCombo, isDark),
              _buildHeroKpi('Cancel', 'Anytime, no lock-in', palette, fontCombo, isDark),
              _buildHeroKpi('99.98%', 'Turnstile uptime', palette, fontCombo, isDark),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroKpi(
    String figure,
    String label,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          figure,
          style: fontCombo.headingStyleBuilder(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary(isDark),
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        Text(
          label,
          style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textMuted(isDark)),
        ),
      ],
    );
  }

  /// Stitch Live Operations Console Preview Card (replaces legacy Zeus artwork)
  Widget _buildHeroTelemetryPreviewCard(
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(DesignTokens.space24),
      decoration: BoxDecoration(
        color: palette.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: palette.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: DesignTokens.space16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border(isDark))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Downtown Flagship',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary(isDark),
                        ),
                      ),
                      Text(
                        'Turnstile #01 • Live Telemetry',
                        style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                  ),
                  child: Text(
                    'Online',
                    style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.success),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesignTokens.space16),

          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.raised(isDark),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    border: Border.all(color: palette.border(isDark)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Floor occupancy', style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark))),
                      const SizedBox(height: 4),
                      Text(
                        '42 / 120',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary(isDark),
                        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '35% capacity',
                        style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.success),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: DesignTokens.space12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.raised(isDark),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    border: Border.all(color: palette.border(isDark)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Today's collections", style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark))),
                      const SizedBox(height: 4),
                      Text(
                        '₹24,850',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary(isDark),
                        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'UPI • Card • Cash',
                        style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DesignTokens.space12),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.raised(isDark),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              border: Border.all(color: palette.border(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Latest push notification dispatch',
                        overflow: TextOverflow.ellipsis,
                        style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('Firebase FCM', style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w600, color: accentColor)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '"Hi Marcus! Check-in logged at 06:42 AM. Today\'s split: Upper Body Power (4×8 Bench)."',
                  style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textPrimary(isDark)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoreModulesSection(
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    final modules = [
      (
        tag: 'ACCESS CONTROL',
        title: 'Turnstile & Member RFID / QR',
        desc: 'Sub-second QR scan and RFID badge processing with automated duplicate check prevention, floor capacity alarms, and offline cache fallback.',
        icon: Icons.qr_code_2_rounded,
      ),
      (
        tag: 'ENGAGEMENT & PUSH',
        title: 'Firebase Notification & Engagement Hub',
        desc: 'Targeted push alerts, daily 06:00 AM workouts, payment confirmations, and renewal reminders across member Android, iOS & Web apps via FCM.',
        icon: Icons.notifications_active_outlined,
      ),
      (
        tag: 'FITNESS ENGINE',
        title: 'Workout Splits & Biometric Tracking',
        desc: 'Coach routine prescription builder with 7-day splits, rest timers, body measurement logs, BMI tracking, and personal milestone reviews.',
        icon: Icons.fitness_center_rounded,
      ),
      (
        tag: 'FINANCIAL LEDGER',
        title: 'UPI Billing & GST Invoices',
        desc: 'Audit-logged payment collections across Cash, UPI QR, and Card channels with automated GST-compliant tax invoices included in the ₹2,000 plan.',
        icon: Icons.receipt_long_rounded,
      ),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'COMPLETE OPERATIONS PLATFORM',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: accentColor),
              ),
              const SizedBox(height: 4),
              Text(
                'Engineered for gym owners, managers & strength coaches',
                style: fontCombo.headingStyleBuilder(fontSize: 24, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark)),
              ),
              const SizedBox(height: DesignTokens.space20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isTwoCol = constraints.maxWidth >= 720;
                  final itemWidth = isTwoCol ? (constraints.maxWidth - 20) / 2 : constraints.maxWidth;
                  return Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    children: modules.map((m) {
                      return SizedBox(
                        width: itemWidth,
                        child: Container(
                          padding: const EdgeInsets.all(DesignTokens.space24),
                          decoration: BoxDecoration(
                            color: palette.card(isDark),
                            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                            border: Border.all(color: palette.border(isDark)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(m.tag, style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w700, color: accentColor))),
                                  const SizedBox(width: 8),
                                  Icon(m.icon, size: 20, color: palette.textMuted(isDark)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(m.title, style: fontCombo.headingStyleBuilder(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary(isDark))),
                              const SizedBox(height: 6),
                              Text(m.desc, style: fontCombo.bodyStyleBuilder(fontSize: 13, height: 1.45, color: palette.textSecondary(isDark))),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMultiBranchSection(
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    final branches = [
      (name: 'Downtown Flagship', code: 'BR-01', current: 42, max: 120, primaryBar: true),
      (name: 'Westside Wellness', code: 'BR-02', current: 28, max: 90, primaryBar: false),
      (name: 'Harbor Performance', code: 'BR-03', current: 19, max: 80, primaryBar: false),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ENTERPRISE MULTI-TENANCY',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: accentColor),
              ),
              const SizedBox(height: 4),
              Text(
                'Cross-facility oversight with strict tenant isolation',
                style: fontCombo.headingStyleBuilder(fontSize: 24, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark)),
              ),
              const SizedBox(height: DesignTokens.space20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isThreeCol = constraints.maxWidth >= 820;
                  final itemWidth = isThreeCol ? (constraints.maxWidth - 40) / 3 : constraints.maxWidth;
                  return Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    children: branches.map((b) {
                      final pct = ((b.current / b.max) * 100).round();
                      return SizedBox(
                        width: itemWidth,
                        child: Container(
                          padding: const EdgeInsets.all(DesignTokens.space24),
                          decoration: BoxDecoration(
                            color: palette.card(isDark),
                            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                            border: Border.all(color: palette.border(isDark)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(b.name, style: fontCombo.headingStyleBuilder(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary(isDark)))),
                                  const SizedBox(width: 8),
                                  Text(b.code, style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark))),
                                ],
                              ),
                              const SizedBox(height: DesignTokens.space16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text('${b.current} / ${b.max} on floor', style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textPrimary(isDark)))),
                                  const SizedBox(width: 8),
                                  Text('$pct%', style: fontCombo.bodyStyleBuilder(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.success)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                                child: LinearProgressIndicator(
                                  value: b.current / b.max,
                                  minHeight: 7,
                                  backgroundColor: palette.raised(isDark),
                                  valueColor: AlwaysStoppedAnimation<Color>(b.primaryBar ? accentColor : palette.textSecondary(isDark)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPricingSection(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    final badgeTextColor = ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light
        ? const Color(0xFF0A0A0A)
        : Colors.white;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'TRANSPARENT SAAS TIERS',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: accentColor),
              ),
              const SizedBox(height: 4),
              Text(
                '1-Month Free Trial, Then ₹2,000 Only',
                textAlign: TextAlign.center,
                style: fontCombo.headingStyleBuilder(fontSize: 26, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark)),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Text(
                  'Try free for 1 month with full feature access. No payment or credit card needed to register. Cancel anytime with zero penalty.',
                  textAlign: TextAlign.center,
                  style: fontCombo.bodyStyleBuilder(fontSize: 14, color: palette.textSecondary(isDark)),
                ),
              ),
              const SizedBox(height: DesignTokens.space24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isTwoCol = constraints.maxWidth >= 760;
                  final starterCard = Container(
                    padding: const EdgeInsets.all(DesignTokens.space24),
                    decoration: BoxDecoration(
                      color: palette.card(isDark),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      border: Border.all(color: accentColor, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text('Full Platform Access', style: fontCombo.headingStyleBuilder(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark))),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(DesignTokens.radiusXs)),
                              child: Text('TRY 1 MONTH FREE', style: fontCombo.bodyStyleBuilder(fontSize: 10, fontWeight: FontWeight.w700, color: badgeTextColor)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text('₹2,000', style: fontCombo.headingStyleBuilder(fontSize: 34, fontWeight: FontWeight.w800, color: palette.textPrimary(isDark))),
                            Text('only after 1-month trial', style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textMuted(isDark))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('₹0 Due Today • Free billing for 30 days • Cancel anytime', style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textSecondary(isDark))),
                        const Divider(height: 28),
                        ...[
                          '1-Month 100% Free Trial with full unrestricted access',
                          'Firebase Cloud Messaging Hub for member Android, iOS & Web push',
                          'Turnstile RFID & QR attendance integration (99.98% uptime)',
                          '7-Day workout splits, biometrics & BMI tracking',
                          'Automated UPI QR payments & GST tax invoice PDFs',
                        ].map((f) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.check_rounded, size: 16, color: accentColor),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(f, style: fontCombo.bodyStyleBuilder(fontSize: 13, color: palette.textPrimary(isDark)))),
                                ],
                              ),
                            )),
                        const SizedBox(height: 16),
                        AppButton(
                          text: 'Start 1-month free trial (₹0 today)',
                          isFullWidth: true,
                          size: ButtonSize.lg,
                          variant: ButtonVariant.primary,
                          onPressed: () => _goToSignup(context, isDark),
                        ),
                      ],
                    ),
                  );

                  final enterpriseCard = Container(
                    padding: const EdgeInsets.all(DesignTokens.space24),
                    decoration: BoxDecoration(
                      color: palette.card(isDark),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      border: Border.all(color: palette.border(isDark)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text('Multi-Branch & Enterprise', style: fontCombo.headingStyleBuilder(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark))),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: palette.raised(isDark), borderRadius: BorderRadius.circular(DesignTokens.radiusXs)),
                              child: Text('FRANCHISE', style: fontCombo.bodyStyleBuilder(fontSize: 10, fontWeight: FontWeight.w700, color: palette.textSecondary(isDark))),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text('Custom', style: fontCombo.headingStyleBuilder(fontSize: 34, fontWeight: FontWeight.w800, color: palette.textPrimary(isDark))),
                            Text('/ enterprise rollout', style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textMuted(isDark))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('For franchise networks, multi-location gym chains & custom hardware setups', style: fontCombo.bodyStyleBuilder(fontSize: 12, color: palette.textSecondary(isDark))),
                        const Divider(height: 28),
                        ...[
                          'Everything in Full Platform Access included',
                          'Centralized multi-branch HQ dashboard with cross-branch roaming',
                          'Custom turnstile hardware bridge (Facial, RFID & QR)',
                          'Priority Enterprise SLA & white-glove database migration',
                          'Custom staff RBAC & franchise financial audit reporting',
                        ].map((f) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.check_rounded, size: 16, color: palette.textSecondary(isDark)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(f, style: fontCombo.bodyStyleBuilder(fontSize: 13, color: palette.textPrimary(isDark)))),
                                ],
                              ),
                            )),
                        const SizedBox(height: 16),
                        AppButton(
                          text: 'Connect on WhatsApp (+91 83743 86604)',
                          icon: Icons.chat_bubble_rounded,
                          isFullWidth: true,
                          size: ButtonSize.lg,
                          variant: ButtonVariant.secondary,
                          onPressed: _openWhatsApp,
                        ),
                      ],
                    ),
                  );

                  if (isTwoCol) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: starterCard),
                        const SizedBox(width: 20),
                        Expanded(child: enterpriseCard),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      starterCard,
                      const SizedBox(height: 20),
                      enterpriseCard,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCtaBanner(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(DesignTokens.space24),
            decoration: BoxDecoration(
              color: palette.card(isDark),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              border: Border.all(color: palette.border(isDark)),
            ),
            child: Wrap(
              spacing: 20,
              runSpacing: 16,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ready to modernize your gym facility?',
                        style: fontCombo.headingStyleBuilder(fontSize: 22, fontWeight: FontWeight.w700, color: palette.textPrimary(isDark)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Start your 1-month free trial today. After 1 month, full platform access continues at ₹2,000 only. Reach us on WhatsApp (+91 83743 86604) or ekametechnologie@gmail.com.',
                        style: fontCombo.bodyStyleBuilder(fontSize: 13, color: palette.textSecondary(isDark)),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    AppButton(
                      text: 'Start 1-month free',
                      icon: Icons.card_giftcard_rounded,
                      size: ButtonSize.md,
                      variant: ButtonVariant.primary,
                      onPressed: () => _goToSignup(context, isDark),
                    ),
                    AppButton(
                      text: 'WhatsApp: 8374386604',
                      icon: Icons.chat_bubble_rounded,
                      size: ButtonSize.md,
                      variant: ButtonVariant.secondary,
                      onPressed: _openWhatsApp,
                    ),
                    AppButton(
                      text: 'Sign in',
                      icon: Icons.login_rounded,
                      size: ButtonSize.md,
                      variant: ButtonVariant.secondary,
                      onPressed: () => _goToLogin(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    Color accentColor,
    bool isDark,
  ) {
    final badgeTextColor = ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light
        ? const Color(0xFF0A0A0A)
        : Colors.white;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space24, horizontal: DesignTokens.space24),
      decoration: BoxDecoration(
        color: palette.surface(isDark),
        border: Border(top: BorderSide(color: palette.border(isDark))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Wrap(
            spacing: 16,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                    ),
                    child: Center(
                      child: Text(
                        'G',
                        style: fontCombo.headingStyleBuilder(fontSize: 12, fontWeight: FontWeight.w800, color: badgeTextColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'GimXSoft SaaS Platform',
                    style: fontCombo.bodyStyleBuilder(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary(isDark)),
                  ),
                ],
              ),
              Text(
                'WhatsApp: +91 83743 86604 • Inquiries: ekametechnologie@gmail.com',
                style: fontCombo.bodyStyleBuilder(fontSize: 11, color: palette.textMuted(isDark)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
