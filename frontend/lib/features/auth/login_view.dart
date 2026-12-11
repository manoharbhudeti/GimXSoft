import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/theme/theme_customization_models.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import 'auth_provider.dart';

class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _emailController = TextEditingController(text: 'admin@titanfit.com');
  final _passwordController = TextEditingController(text: 'Admin123!');
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (_formKey.currentState?.validate() ?? false) {
      final success = await ref.read(authProvider.notifier).login(
            _emailController.text,
            _passwordController.text,
          );
      if (success && mounted) {
        final user = ref.read(authProvider).user;
        final target = user?.isSuperAdmin == true
            ? '/super-admin'
            : (user?.isMember == true ? '/member' : '/dashboard');
        GoRouter.maybeOf(context)?.go(target);
      }
    }
  }

  void _quickFill(String email, String password) {
    if (ref.read(authProvider).isLoading) return;
    _emailController.text = email;
    _passwordController.text = password;
    _handleLogin();
  }

  void _navigateToSignup() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/signup');
    } else {
      _showRegisterDialog();
    }
  }

  void _showRegisterDialog() {
    final nameCtrl = TextEditingController();
    final slugCtrl = TextEditingController();
    final adminNameCtrl = TextEditingController();
    final adminEmailCtrl = TextEditingController();
    final adminPassCtrl = TextEditingController();
    final branchNameCtrl = TextEditingController();
    final regFormKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        final selectedTheme = ref.read(selectedThemeProvider);
        final palette = selectedTheme.palette;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        return Dialog(
          backgroundColor: palette.card(isDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            side: BorderSide(color: palette.border(isDark)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space24),
              child: Form(
                key: regFormKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Register Gym Organization',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary(isDark),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: DesignTokens.space16),
                      AppTextField(
                        label: 'Gym / Enterprise Name',
                        hint: 'e.g. Apex Performance Club',
                        controller: nameCtrl,
                        prefixIcon: Icons.fitness_center,
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Tenant URL Slug',
                        hint: 'e.g. apex-club',
                        controller: slugCtrl,
                        prefixIcon: Icons.link,
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Initial Branch Name',
                        hint: 'e.g. Downtown Central',
                        controller: branchNameCtrl,
                        prefixIcon: Icons.storefront,
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Admin Full Name',
                        hint: 'e.g. John Doe',
                        controller: adminNameCtrl,
                        prefixIcon: Icons.person,
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Admin Email',
                        hint: 'john@apexclub.com',
                        controller: adminEmailCtrl,
                        prefixIcon: Icons.email,
                        validator: (v) => v?.contains('@') != true ? 'Valid email required' : null,
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Admin Password',
                        hint: 'Minimum 6 characters',
                        controller: adminPassCtrl,
                        isPassword: true,
                        prefixIcon: Icons.lock,
                        validator: (v) => (v?.length ?? 0) < 6 ? 'Min 6 characters' : null,
                      ),
                      const SizedBox(height: DesignTokens.space24),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          AppButton(
                            text: 'Cancel',
                            variant: ButtonVariant.ghost,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                          AppButton(
                            text: 'Create Organization',
                            variant: ButtonVariant.primary,
                            onPressed: () async {
                              if (regFormKey.currentState?.validate() ?? false) {
                                Navigator.of(ctx).pop();
                                final ok = await ref.read(authProvider.notifier).registerTenant(
                                      gymName: nameCtrl.text,
                                      slug: slugCtrl.text,
                                      adminFullName: adminNameCtrl.text,
                                      adminEmail: adminEmailCtrl.text,
                                      adminPassword: adminPassCtrl.text,
                                      branchName: branchNameCtrl.text,
                                    );
                                if (ok && mounted) {
                                  GoRouter.maybeOf(context)?.go('/dashboard');
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTheme = ref.watch(selectedThemeProvider);
    final fontCombo = ref.watch(fontCombinationProvider);
    final palette = selectedTheme.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeNotifier = ref.watch(themeModeProvider.notifier);
    final authState = ref.watch(authProvider);
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= DesignTokens.breakpointTablet;
    final accentColor = palette.id == ThemePaletteId.wineAndSand ? const Color(0xFFF7F4EE) : palette.primary;

    return Scaffold(
      backgroundColor: palette.background(isDark),
      body: Column(
        children: [
          // Top Navigation Bar
          Container(
            height: 56,
            padding: EdgeInsets.symmetric(
              horizontal: width < 480 ? DesignTokens.space12 : DesignTokens.space24,
            ),
            decoration: BoxDecoration(
              color: palette.surface(isDark),
              border: Border(bottom: BorderSide(color: palette.border(isDark))),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Row(
                  children: [
                    Flexible(
                      child: InkWell(
                        onTap: () => GoRouter.maybeOf(context)?.go('/'),
                        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                        child: Row(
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
                                    color: palette.id == ThemePaletteId.wineAndSand
                                        ? const Color(0xFF380811)
                                        : (palette.id == ThemePaletteId.blaze
                                            ? const Color(0xFF0A0A0A)
                                            : Colors.white),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'GimXSoft',
                                overflow: TextOverflow.ellipsis,
                                style: fontCombo.headingStyleBuilder(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary(isDark),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (width >= 500)
                      TextButton.icon(
                        onPressed: () => GoRouter.maybeOf(context)?.go('/'),
                        icon: Icon(Icons.arrow_back_rounded, size: 15, color: palette.textSecondary(isDark)),
                        label: Text(
                          'Landing Page',
                          style: fontCombo.bodyStyleBuilder(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: palette.textSecondary(isDark),
                          ),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: 'Landing Page',
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        onPressed: () => GoRouter.maybeOf(context)?.go('/'),
                        icon: Icon(Icons.arrow_back_rounded, size: 18, color: palette.textSecondary(isDark)),
                      ),
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                        size: 18,
                        color: palette.textSecondary(isDark),
                      ),
                      splashRadius: 16,
                      onPressed: () => themeNotifier.toggle(),
                    ),
                    const SizedBox(width: 6),
                    AppButton(
                      text: width < 400 ? 'Trial' : 'Free trial',
                      icon: Icons.rocket_launch_rounded,
                      size: ButtonSize.sm,
                      variant: ButtonVariant.primary,
                      onPressed: _navigateToSignup,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Center Content
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(width < 480 ? DesignTokens.space16 : DesignTokens.space24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isDesktop ? 1020 : 440),
                  child: isDesktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Left Brand Panel
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: DesignTokens.space48),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: palette.raised(isDark),
                                        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                                        border: Border.all(color: palette.border(isDark)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'ATHLETIC CLUB & FRANCHISE OS',
                                            style: fontCombo.bodyStyleBuilder(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.4,
                                              color: palette.textPrimary(isDark),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: DesignTokens.space20),
                                    Text(
                                      'Smarter fitness.\nSimpler management.',
                                      style: fontCombo.headingStyleBuilder(
                                        fontSize: 36,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                        height: 1.15,
                                        color: palette.textPrimary(isDark),
                                      ),
                                    ),
                                    const SizedBox(height: DesignTokens.space16),
                                    Text(
                                      'An all-in-one gym operations console unifying turnstile check-ins, Firebase push notification automation, UPI billing, staff RBAC, and multi-branch telemetry.',
                                      style: fontCombo.bodyStyleBuilder(
                                        fontSize: 14,
                                        color: palette.textSecondary(isDark),
                                        height: 1.5,
                                      ),
                                    ),
                                    const SizedBox(height: DesignTokens.space24),
                                    _FeatureBullet(
                                      icon: Icons.shield_outlined,
                                      title: 'Multi-Tenant Security',
                                      subtitle: 'Strict tenant isolation and granular role permissions',
                                      palette: palette,
                                      fontCombo: fontCombo,
                                      isDark: isDark,
                                      accentColor: accentColor,
                                    ),
                                    const SizedBox(height: DesignTokens.space12),
                                    _FeatureBullet(
                                      icon: Icons.qr_code_scanner_rounded,
                                      title: 'High-Speed Reception Terminal',
                                      subtitle: 'Sub-second RFID & QR check-ins with anti-duplicate guards',
                                      palette: palette,
                                      fontCombo: fontCombo,
                                      isDark: isDark,
                                      accentColor: accentColor,
                                    ),
                                    const SizedBox(height: DesignTokens.space12),
                                    _FeatureBullet(
                                      icon: Icons.notifications_active_rounded,
                                      title: 'Notification & Engagement Hub (FCM)',
                                      subtitle: 'Member push alerts, daily workouts, and automated dues reminders',
                                      palette: palette,
                                      fontCombo: fontCombo,
                                      isDark: isDark,
                                      accentColor: accentColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Right Login Card
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 430),
                              child: _buildLoginCard(context, palette, fontCombo, isDark, authState, accentColor),
                            ),
                          ],
                        )
                      : _buildLoginCard(context, palette, fontCombo, isDark, authState, accentColor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    bool isDark,
    AuthState authState,
    Color accentColor,
  ) {
    final isCompact = MediaQuery.of(context).size.width < 480;
    return Container(
      padding: EdgeInsets.all(isCompact ? DesignTokens.space16 : DesignTokens.space24),
      decoration: BoxDecoration(
        color: palette.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: palette.border(isDark)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.fitness_center_rounded,
                      color: palette.id == ThemePaletteId.wineAndSand
                          ? const Color(0xFF380811)
                          : (palette.id == ThemePaletteId.blaze
                              ? const Color(0xFF0A0A0A)
                              : Colors.white),
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: DesignTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sign in to GimXSoft',
                        style: fontCombo.headingStyleBuilder(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary(isDark),
                        ),
                      ),
                      Text(
                        'Access your club management dashboard',
                        style: fontCombo.bodyStyleBuilder(
                          fontSize: 12,
                          color: palette.textMuted(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space24),

            if (authState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  border: Border.all(color: AppColors.error.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        authState.errorMessage!,
                        style: fontCombo.bodyStyleBuilder(fontSize: 13, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DesignTokens.space16),
            ],

            AppTextField(
              label: 'Email or User ID',
              hint: 'admin@titanfit.com or superadmin',
              controller: _emailController,
              prefixIcon: Icons.person_outline,
              keyboardType: TextInputType.text,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Please enter your email or user ID' : null,
            ),
            const SizedBox(height: DesignTokens.space16),

            AppTextField(
              label: 'Password',
              hint: '••••••••',
              controller: _passwordController,
              prefixIcon: Icons.lock_outline,
              isPassword: true,
              onSubmitted: (_) => _handleLogin(),
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Password required' : null,
            ),
            const SizedBox(height: DesignTokens.space24),

            AppButton(
              text: 'Sign In to Workspace',
              isFullWidth: true,
              size: ButtonSize.lg,
              isLoading: authState.isLoading,
              onPressed: _handleLogin,
            ),
            const SizedBox(height: DesignTokens.space20),

            // One-Click Demo Quick Switchers
            Text(
              'ONE-CLICK DEMO ACCOUNTS',
              style: fontCombo.bodyStyleBuilder(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: palette.textMuted(isDark),
              ),
            ),
            const SizedBox(height: DesignTokens.space8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _DemoChip(
                  label: 'Gym Owner',
                  onTap: () => _quickFill('admin@titanfit.com', 'Admin123!'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
                _DemoChip(
                  label: 'Branch Manager',
                  onTap: () => _quickFill('sarah.manager@titanfit.com', 'Manager123!'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
                _DemoChip(
                  label: 'Reception Desk',
                  onTap: () => _quickFill('marcus.desk@titanfit.com', 'Staff123!'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
                _DemoChip(
                  label: 'Personal Trainer',
                  onTap: () => _quickFill('david.trainer@titanfit.com', 'Trainer123!'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
                _DemoChip(
                  label: 'Member App (Demo)',
                  onTap: () => _quickFill('member@titanfit.com', 'Member123!'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
                _DemoChip(
                  label: 'Super Admin',
                  onTap: () => _quickFill('superadmin', 'pw'),
                  palette: palette,
                  fontCombo: fontCombo,
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space20),

            const Divider(),
            const SizedBox(height: DesignTokens.space8),

            Center(
              child: TextButton(
                onPressed: _navigateToSignup,
                child: Text(
                  'New to GimXSoft? Start 1-Month Free Trial / Signup →',
                  style: fontCombo.bodyStyleBuilder(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: accentColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final AppThemePalette palette;
  final AppFontCombination fontCombo;
  final bool isDark;
  final Color accentColor;

  const _FeatureBullet({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.fontCombo,
    required this.isDark,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: palette.border(isDark)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: palette.raised(isDark),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: DesignTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: fontCombo.headingStyleBuilder(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: fontCombo.bodyStyleBuilder(
                    fontSize: 12,
                    color: palette.textSecondary(isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final AppThemePalette palette;
  final AppFontCombination fontCombo;
  final bool isDark;

  const _DemoChip({
    required this.label,
    required this.onTap,
    required this.palette,
    required this.fontCombo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.raised(isDark),
          borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
          border: Border.all(color: palette.border(isDark)),
        ),
        child: Text(
          label,
          style: fontCombo.bodyStyleBuilder(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary(isDark),
          ),
        ),
      ),
    );
  }
}
