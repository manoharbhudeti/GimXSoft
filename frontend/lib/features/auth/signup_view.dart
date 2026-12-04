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

/// Dedicated Gym Signup & 1-Month Free Trial Onboarding Page (/signup).
/// Preserves both Trial registration (registerTrial) and Full Organization registration (registerTenant).
class SignupView extends ConsumerStatefulWidget {
  const SignupView({super.key});

  @override
  ConsumerState<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends ConsumerState<SignupView> {
  bool _isTrialMode = true;
  bool _slugEditedManually = false;
  final _formKey = GlobalKey<FormState>();

  final _gymNameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _branchNameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _gymNameCtrl.addListener(_syncSlugFromGymName);
  }

  void _syncSlugFromGymName() {
    if (_slugEditedManually) return;
    final clean = _gymNameCtrl.text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (_slugCtrl.text != clean) {
      _slugCtrl.text = clean;
    }
  }

  @override
  void dispose() {
    _gymNameCtrl.removeListener(_syncSlugFromGymName);
    _gymNameCtrl.dispose();
    _slugCtrl.dispose();
    _branchNameCtrl.dispose();
    _cityCtrl.dispose();
    _phoneCtrl.dispose();
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    bool ok;
    if (_isTrialMode) {
      ok = await ref.read(authProvider.notifier).registerTrial(
            gymName: _gymNameCtrl.text,
            adminFullName: _fullNameCtrl.text,
            adminEmail: _emailCtrl.text,
            adminPassword: _passwordCtrl.text,
            branchName: _branchNameCtrl.text.trim().isEmpty ? null : _branchNameCtrl.text,
            phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text,
            city: _cityCtrl.text.trim().isEmpty ? null : _cityCtrl.text,
          );
    } else {
      ok = await ref.read(authProvider.notifier).registerTenant(
            gymName: _gymNameCtrl.text,
            slug: _slugCtrl.text,
            adminFullName: _fullNameCtrl.text,
            adminEmail: _emailCtrl.text,
            adminPassword: _passwordCtrl.text,
            branchName: _branchNameCtrl.text,
            branchCity: _cityCtrl.text,
            phone: _phoneCtrl.text,
          );
    }

    if (ok && mounted) {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTheme = ref.watch(selectedThemeProvider);
    final fontCombo = ref.watch(fontCombinationProvider);
    final palette = selectedTheme.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeNotifier = ref.watch(themeModeProvider.notifier);
    final authState = ref.watch(authProvider);
    final isDesktop = MediaQuery.of(context).size.width >= DesignTokens.breakpointTablet;
    final accentColor = palette.id == ThemePaletteId.wineAndSand ? const Color(0xFFF7F4EE) : palette.primary;

    return Scaffold(
      backgroundColor: palette.background(isDark),
      body: Column(
        children: [
          // Top Header Bar
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space24),
            decoration: BoxDecoration(
              color: palette.surface(isDark),
              border: Border(bottom: BorderSide(color: palette.border(isDark))),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => context.go('/'),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      child: Row(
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
                          const SizedBox(width: 10),
                          Text(
                            'GimXSoft',
                            style: fontCombo.headingStyleBuilder(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => context.go('/'),
                      icon: Icon(Icons.arrow_back_rounded, size: 15, color: palette.textSecondary(isDark)),
                      label: Text(
                        'Landing Page',
                        style: fontCombo.bodyStyleBuilder(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary(isDark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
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
                    const SizedBox(width: 8),
                    AppButton(
                      text: 'Sign in',
                      size: ButtonSize.sm,
                      variant: ButtonVariant.secondary,
                      onPressed: () => context.go('/login'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Content
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DesignTokens.space24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isDesktop ? 1040 : 500),
                  child: isDesktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Padding(
                                padding: const EdgeInsets.only(right: DesignTokens.space40, top: DesignTokens.space12),
                                child: _buildLeftValueColumn(palette, fontCombo, isDark, accentColor),
                              ),
                            ),
                            Expanded(
                              flex: 6,
                              child: _buildSignupCard(context, palette, fontCombo, isDark, authState, accentColor),
                            ),
                          ],
                        )
                      : _buildSignupCard(context, palette, fontCombo, isDark, authState, accentColor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftValueColumn(
    AppThemePalette palette,
    AppFontCombination fontCombo,
    bool isDark,
    Color accentColor,
  ) {
    return Column(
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
              Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(
                '1-MONTH FREE TRIAL • ₹0 DUE TODAY',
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
          'Launch your gym operations console in 60 seconds.',
          style: fontCombo.headingStyleBuilder(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.15,
            color: palette.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: DesignTokens.space12),
        Text(
          'Start with 30 days completely free — no credit card required. Full platform access continues at ₹2,000/month after trial.',
          style: fontCombo.bodyStyleBuilder(
            fontSize: 14,
            height: 1.5,
            color: palette.textSecondary(isDark),
          ),
        ),
        const SizedBox(height: DesignTokens.space24),
        _SignupHighlightTile(
          icon: Icons.qr_code_scanner_rounded,
          title: 'Turnstile & RFID / QR Ready',
          subtitle: 'Instant reception check-in terminal with duplicate protection.',
          palette: palette,
          fontCombo: fontCombo,
          isDark: isDark,
          accentColor: accentColor,
        ),
        const SizedBox(height: 12),
        _SignupHighlightTile(
          icon: Icons.notifications_active_rounded,
          title: 'Notification & Engagement Hub',
          subtitle: 'Automated daily workouts, payment receipts, and expiry push via FCM.',
          palette: palette,
          fontCombo: fontCombo,
          isDark: isDark,
          accentColor: accentColor,
        ),
        const SizedBox(height: 12),
        _SignupHighlightTile(
          icon: Icons.receipt_long_rounded,
          title: 'Automated UPI & GST Invoices',
          subtitle: 'Track member renewals, payment channels, and pending dues.',
          palette: palette,
          fontCombo: fontCombo,
          isDark: isDark,
          accentColor: accentColor,
        ),
      ],
    );
  }

  Widget _buildSignupCard(
    BuildContext context,
    AppThemePalette palette,
    AppFontCombination fontCombo,
    bool isDark,
    AuthState authState,
    Color accentColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(DesignTokens.space24),
      decoration: BoxDecoration(
        color: palette.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: palette.border(isDark)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isTrialMode ? 'Start 1-Month Free Trial' : 'Register Gym Organization',
              style: fontCombo.headingStyleBuilder(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isTrialMode
                  ? 'Zero payment needed today. Instant access to your dashboard.'
                  : 'Configure your custom tenant slug and primary branch.',
              style: fontCombo.bodyStyleBuilder(
                fontSize: 13,
                color: palette.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: DesignTokens.space16),

            // Mode Tabs
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: palette.raised(isDark),
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                border: Border.all(color: palette.border(isDark)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _isTrialMode = true),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _isTrialMode ? palette.card(isDark) : Colors.transparent,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                          border: _isTrialMode ? Border.all(color: palette.border(isDark)) : null,
                        ),
                        child: Center(
                          child: Text(
                            '1-Month Free Trial (₹0)',
                            style: fontCombo.bodyStyleBuilder(
                              fontSize: 12,
                              fontWeight: _isTrialMode ? FontWeight.w600 : FontWeight.w400,
                              color: _isTrialMode ? palette.textPrimary(isDark) : palette.textSecondary(isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _isTrialMode = false),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: !_isTrialMode ? palette.card(isDark) : Colors.transparent,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
                          border: !_isTrialMode ? Border.all(color: palette.border(isDark)) : null,
                        ),
                        child: Center(
                          child: Text(
                            'Full Org Setup',
                            style: fontCombo.bodyStyleBuilder(
                              fontSize: 12,
                              fontWeight: !_isTrialMode ? FontWeight.w600 : FontWeight.w400,
                              color: !_isTrialMode ? palette.textPrimary(isDark) : palette.textSecondary(isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DesignTokens.space16),

            if (authState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  border: Border.all(color: AppColors.error.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        authState.errorMessage!,
                        style: fontCombo.bodyStyleBuilder(fontSize: 12, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DesignTokens.space16),
            ],

            AppTextField(
              label: 'Gym / Fitness Club Name',
              hint: 'e.g. Iron Forge Fitness',
              controller: _gymNameCtrl,
              prefixIcon: Icons.fitness_center_rounded,
              validator: (v) => v?.trim().isEmpty == true ? 'Gym name is required' : null,
            ),
            const SizedBox(height: DesignTokens.space12),

            if (!_isTrialMode) ...[
              AppTextField(
                label: 'Tenant URL Slug',
                hint: 'e.g. iron-forge',
                controller: _slugCtrl,
                prefixIcon: Icons.link_rounded,
                onChanged: (_) => _slugEditedManually = true,
                validator: (v) => (!_isTrialMode && (v?.trim().isEmpty ?? true)) ? 'Tenant slug is required' : null,
              ),
              const SizedBox(height: DesignTokens.space12),
            ],

            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: _isTrialMode ? 'Branch Name (Optional)' : 'Initial Branch Name',
                    hint: 'e.g. Downtown Main',
                    controller: _branchNameCtrl,
                    prefixIcon: Icons.storefront_outlined,
                    validator: (v) => (!_isTrialMode && (v?.trim().isEmpty ?? true)) ? 'Branch name required' : null,
                  ),
                ),
                const SizedBox(width: DesignTokens.space12),
                Expanded(
                  child: AppTextField(
                    label: 'City (Optional)',
                    hint: 'e.g. Bengaluru',
                    controller: _cityCtrl,
                    prefixIcon: Icons.location_city_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space12),

            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Admin Full Name',
                    hint: 'e.g. Vikram Malhotra',
                    controller: _fullNameCtrl,
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (v) => v?.trim().isEmpty == true ? 'Full name is required' : null,
                  ),
                ),
                const SizedBox(width: DesignTokens.space12),
                Expanded(
                  child: AppTextField(
                    label: 'Contact Phone (Optional)',
                    hint: '+91 83743 86604',
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space12),

            AppTextField(
              label: 'Admin Work Email',
              hint: 'owner@ironforge.com',
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: Icons.mail_outline_rounded,
              validator: (v) => v?.contains('@') != true ? 'Valid email address required' : null,
            ),
            const SizedBox(height: DesignTokens.space12),

            AppTextField(
              label: 'Create Admin Password',
              hint: 'Minimum 6 characters',
              controller: _passwordCtrl,
              isPassword: true,
              prefixIcon: Icons.lock_outline_rounded,
              onSubmitted: (_) => _handleSubmit(),
              validator: (v) => (v?.length ?? 0) < 6 ? 'Minimum 6 characters required' : null,
            ),
            const SizedBox(height: DesignTokens.space20),

            AppButton(
              text: _isTrialMode ? 'Claim 1-Month Free Trial (₹0) →' : 'Create Organization →',
              icon: Icons.check_circle_outline_rounded,
              isFullWidth: true,
              size: ButtonSize.lg,
              isLoading: authState.isLoading,
              onPressed: _handleSubmit,
            ),
            const SizedBox(height: DesignTokens.space16),

            const Divider(),
            const SizedBox(height: DesignTokens.space8),

            Center(
              child: TextButton(
                onPressed: () => context.go('/login'),
                child: Text(
                  'Already an existing admin or customer? Sign in →',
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

class _SignupHighlightTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final AppThemePalette palette;
  final AppFontCombination fontCombo;
  final bool isDark;
  final Color accentColor;

  const _SignupHighlightTile({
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
          const SizedBox(width: 12),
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
