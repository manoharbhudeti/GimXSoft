import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth/auth_provider.dart';
import 'providers/super_admin_provider.dart';
import 'super_admin_models.dart';

class _SaPalette {
  final Color bg;
  final Color surface;
  final Color panel;
  final Color border;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color accentDark;
  final Color btnBg;
  final Color btnInk;
  final Color emerald;
  final Color amber;
  final Color rose;
  final Color primaryBevel;
  final Color secondaryBevel;

  const _SaPalette({
    required this.bg,
    required this.surface,
    required this.panel,
    required this.border,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentDark,
    required this.btnBg,
    required this.btnInk,
    required this.emerald,
    required this.amber,
    required this.rose,
    required this.primaryBevel,
    required this.secondaryBevel,
  });

  factory _SaPalette.fromMode(SuperAdminThemeMode mode) {
    if (mode == SuperAdminThemeMode.lightBlack) {
      return const _SaPalette(
        bg: Color(0xFFF4F5F7),
        surface: Color(0xFFFFFFFF),
        panel: Color(0xFFF1F3F6),
        border: Color(0xFFD1D5DB),
        ink: Color(0xFF0A0A0A),
        muted: Color(0xFF374151),
        accent: Color(0xFF111827),
        accentDark: Color(0xFF000000),
        btnBg: Color(0xFF111827),
        btnInk: Color(0xFFFFFFFF),
        emerald: Color(0xFF047857),
        amber: Color(0xFFB45309),
        rose: Color(0xFFBE123C),
        primaryBevel: Color(0xFF000000),
        secondaryBevel: Color(0xFFCBD5E1),
      );
    }

    return const _SaPalette(
      bg: Color(0xFF000000),
      surface: Color(0xFF0A0A0A),
      panel: Color(0xFF141414),
      border: Color(0xFF2A2A2A),
      ink: Color(0xFFFACC15),
      muted: Color(0xFFE5C158),
      accent: Color(0xFFFACC15),
      accentDark: Color(0xFFA16207),
      btnBg: Color(0xFFFACC15),
      btnInk: Color(0xFF000000),
      emerald: Color(0xFF34D399),
      amber: Color(0xFFFBBF24),
      rose: Color(0xFFFDA4AF),
      primaryBevel: Color(0xFFA16207),
      secondaryBevel: Color(0xFF000000),
    );
  }
}

enum _SaTab { overview, users, payments, reports }

class SuperAdminView extends ConsumerStatefulWidget {
  const SuperAdminView({super.key});

  @override
  ConsumerState<SuperAdminView> createState() => _SuperAdminViewState();
}

class _SuperAdminViewState extends ConsumerState<SuperAdminView> {
  _SaTab _activeTab = _SaTab.overview;
  String? _selectedTenantId;
  String _searchQuery = '';
  String? _toastMessage;
  bool _busyAction = false;

  void _showToast(String msg) {
    if (!mounted) return;
    setState(() => _toastMessage = msg);
  }

  TextStyle _display(double size, Color color, {FontWeight weight = FontWeight.w700}) =>
      GoogleFonts.spaceGrotesk(fontSize: size, fontWeight: weight, color: color, height: 1.2);

  TextStyle _sans(double size, Color color, {FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color, height: 1.35);

  TextStyle _mono(double size, Color color, {FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.jetBrainsMono(fontSize: size, fontWeight: weight, color: color, height: 1.3);

  String _formatInr(double amount) {
    final intVal = amount.round();
    final str = intVal.abs().toString();
    if (str.length <= 3) return '${intVal < 0 ? '-' : ''}₹$str';
    final lastThree = str.substring(str.length - 3);
    final rest = str.substring(0, str.length - 3);
    final formattedRest = rest.replaceAllMapped(RegExp(r'(\d)(?=(\d{2})+$)'), (m) => '${m[1]},');
    return '${intVal < 0 ? '-' : ''}₹$formattedRest,$lastThree';
  }

  String _formatCommaInt(int value) {
    return value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  String _extractError(Object e) {
    if (e is DioException) {
      final body = e.response?.data;
      if (body is Map) {
        final msg = body['message'] ?? body['detail'] ?? body['title'];
        if (msg != null && msg.toString().trim().isNotEmpty) return msg.toString();
      }
      if (e.message != null && e.message!.trim().isNotEmpty) return e.message!;
    }
    return e.toString();
  }

  Future<void> _exportCsv(int tenantCount) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final csv = await ref.read(superAdminActionsProvider).fetchCsvExport();
      await Clipboard.setData(ClipboardData(text: csv));
      _showToast('Exported $tenantCount tenant admins & SaaS payment ledger (CSV copied to clipboard).');
    } catch (e) {
      _showToast('CSV export failed: ${_extractError(e)}');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _toggleStatus(SuperAdminTenantItem tenant) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final msg = await ref.read(superAdminActionsProvider).toggleTenantStatus(tenant.id);
      _showToast(msg);
    } catch (e) {
      _showToast('Unable to update tenant status: ${_extractError(e)}');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _resetKey(SuperAdminTenantItem tenant) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final msg = await ref.read(superAdminActionsProvider).resetTenantKey(tenant.id);
      _showToast(msg);
    } catch (e) {
      _showToast('Unable to reset key: ${_extractError(e)}');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _settleInvoice(SuperAdminInvoiceItem inv) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final msg = await ref.read(superAdminActionsProvider).settleInvoice(inv.id);
      _showToast(msg);
    } catch (e) {
      _showToast('Failed to settle invoice: ${_extractError(e)}');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _copyInvoiceReceipt(SuperAdminInvoiceItem inv) async {
    final summary =
        'Invoice: ${inv.invoiceNumber}\nTenant & Admin: ${inv.tenantAndAdmin}\nChannel: ${inv.channel}\nAmount (incl. GST): ${_formatInr(inv.amountInclGst)}\nStatus: ${inv.status}';
    await Clipboard.setData(ClipboardData(text: summary));
    _showToast('GST Invoice ${inv.invoiceNumber} summary copied to clipboard.');
  }

  void _openOnboardModal(_SaPalette p) {
    final nameCtrl = TextEditingController();
    final clubCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String selectedPlan = 'Trial (₹0)';
    bool submitting = false;
    String? modalError;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
              boxShadow: [
                BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 1)),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Onboard New Tenant Admin', style: _display(16, p.ink)),
                          ),
                          IconButton(
                            onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                            icon: Icon(Icons.close, size: 20, color: p.muted),
                            tooltip: 'Close modal',
                          ),
                        ],
                      ),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.rose.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.rose.withValues(alpha: 0.4)),
                        ),
                        child: Text(modalError!, style: _sans(12, p.rose)),
                      ),
                    ],
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final twoCol = constraints.maxWidth >= 360;
                        final fields = [
                          _buildModalField(
                            p,
                            label: 'Admin Full Name',
                            hint: 'e.g. Siddharth Nair',
                            controller: nameCtrl,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          _buildModalField(
                            p,
                            label: 'Gym / Club Name',
                            hint: 'e.g. Metro Barbell',
                            controller: clubCtrl,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          _buildModalField(
                            p,
                            label: 'Admin Email',
                            hint: 'admin@metrobarbell.in',
                            controller: emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) => (v == null || !v.contains('@')) ? 'Valid email required' : null,
                          ),
                          _buildModalField(
                            p,
                            label: 'WhatsApp / Phone',
                            hint: '+91 98xxx xxxxx',
                            controller: phoneCtrl,
                            keyboardType: TextInputType.phone,
                          ),
                        ];

                        if (twoCol) {
                          return Column(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: fields[0]),
                                  const SizedBox(width: 12),
                                  Expanded(child: fields[1]),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: fields[2]),
                                  const SizedBox(width: 12),
                                  Expanded(child: fields[3]),
                                ],
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            for (int i = 0; i < fields.length; i++) ...[
                              fields[i],
                              if (i < fields.length - 1) const SizedBox(height: 12),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text('Initial Plan Tier', style: _sans(12, p.muted)),
                    const SizedBox(height: 4),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPlan,
                      isExpanded: true,
                      dropdownColor: p.surface,
                      iconEnabledColor: p.muted,
                      style: _sans(12, p.ink),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: p.bg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: p.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: p.accent),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Trial (₹0)', child: Text('1-Month Free Trial (₹0)')),
                        DropdownMenuItem(value: 'Pro (₹2,000)', child: Text('Pro Plan (₹2,000 / mo)')),
                        DropdownMenuItem(
                            value: 'Enterprise', child: Text('Enterprise Multi-Branch (₹12,000 / mo)')),
                      ],
                      onChanged: submitting
                          ? null
                          : (v) {
                              if (v != null) setModalState(() => selectedPlan = v);
                            },
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _SaSecondaryButton(
                          p: p,
                          label: 'Cancel',
                          onTap: () {
                            if (!submitting) Navigator.of(ctx).pop();
                          },
                        ),
                        _SaPrimaryButton(
                          p: p,
                          label: submitting ? 'Provisioning...' : 'Provision Tenant',
                          onTap: () async {
                            if (submitting || !(formKey.currentState?.validate() ?? false)) return;
                            setModalState(() {
                              submitting = true;
                              modalError = null;
                            });
                            try {
                              final result = await ref.read(superAdminActionsProvider).onboardTenant(
                                    adminName: nameCtrl.text.trim(),
                                    clubName: clubCtrl.text.trim(),
                                    adminEmail: emailCtrl.text.trim(),
                                    phone: phoneCtrl.text.trim(),
                                    planTier: selectedPlan,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (result.newTenantId != null) {
                                _selectedTenantId = result.newTenantId;
                              }
                              _showToast(result.message);
                            } catch (e) {
                              if (ctx.mounted) {
                                setModalState(() {
                                  submitting = false;
                                  modalError = _extractError(e);
                                });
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
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      clubCtrl.dispose();
      emailCtrl.dispose();
      phoneCtrl.dispose();
    });
  }

  Widget _buildModalField(
    _SaPalette p, {
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _sans(12, p.muted)),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          style: _sans(12, p.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: _sans(12, p.muted.withValues(alpha: 0.6)),
            filled: true,
            fillColor: p.bg,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: p.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: p.accent),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: p.rose),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(superAdminThemeProvider);
    final p = _SaPalette.fromMode(themeMode);
    final overviewAsync = ref.watch(superAdminOverviewProvider);

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          _buildHeader(p, themeMode, overviewAsync.asData?.value),
          if (_toastMessage != null)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    MediaQuery.of(context).size.width < 600 ? 12 : 20,
                    12,
                    MediaQuery.of(context).size.width < 600 ? 12 : 20,
                    0,
                  ),
                  child: _buildToastBanner(p, _toastMessage!),
                ),
              ),
            ),
          Expanded(
            child: overviewAsync.when(
              loading: () => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: p.accent),
                    const SizedBox(height: 12),
                    Text('Loading Multi-Tenant Control Plane...', style: _mono(12, p.muted)),
                  ],
                ),
              ),
              error: (err, _) => Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 460),
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(24),
                  decoration: _cardDecoration(p),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off_rounded, color: p.rose, size: 32),
                      const SizedBox(height: 12),
                      Text('Unable to load Control Plane telemetry', style: _display(16, p.ink)),
                      const SizedBox(height: 6),
                      Text(err.toString(), style: _mono(11, p.muted), textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      _SaPrimaryButton(
                        p: p,
                        label: 'Retry',
                        onTap: () => ref.invalidate(superAdminOverviewProvider),
                      ),
                    ],
                  ),
                ),
              ),
              data: (data) {
                final filteredTenants = data.tenants.where((t) {
                  if (_searchQuery.isEmpty) return true;
                  final q = _searchQuery.toLowerCase();
                  return t.adminName.toLowerCase().contains(q) ||
                      t.gymName.toLowerCase().contains(q) ||
                      t.slug.toLowerCase().contains(q) ||
                      t.email.toLowerCase().contains(q);
                }).toList();

                final selectedTenant = data.tenants.isEmpty
                    ? null
                    : data.tenants.firstWhere(
                        (t) => t.id == _selectedTenantId,
                        orElse: () => data.tenants.first,
                      );

                final outerCompact = MediaQuery.of(context).size.width < 600;
                return SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1440),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: outerCompact ? 12 : 20,
                          vertical: outerCompact ? 16 : 24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildKpiStrip(p, data.kpis),
                            const SizedBox(height: 24),
                            if (_activeTab == _SaTab.overview)
                              _buildOverviewTab(p, filteredTenants, selectedTenant),
                            if (_activeTab == _SaTab.users) _buildActiveUsersTab(p, data),
                            if (_activeTab == _SaTab.payments) _buildPaymentsTab(p, data),
                            if (_activeTab == _SaTab.reports) _buildReportsTab(p, data),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(_SaPalette p) => BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 1)),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      );

  Widget _buildHeader(
    _SaPalette p,
    SuperAdminThemeMode themeMode,
    SuperAdminOverviewData? data,
  ) {
    final isLight = themeMode == SuperAdminThemeMode.lightBlack;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 600;
                final isDesktop = constraints.maxWidth >= 1024;
                final brand = _buildBrandBlock(p);
                final navPills = _buildNavPills(p, wrapGrid: constraints.maxWidth < 640);
                final actions = _buildHeaderActions(p, isLight, data?.kpis.onboardedAdmins ?? 0);

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 12 : 20,
                    vertical: 12,
                  ),
                  child: isDesktop
                      ? SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 16,
                            runSpacing: 10,
                            children: [
                              brand,
                              navPills,
                              actions,
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                brand,
                                actions,
                              ],
                            ),
                            const SizedBox(height: 10),
                            navPills,
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrandBlock(_SaPalette p) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: p.btnBg,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [BoxShadow(color: p.primaryBevel, offset: const Offset(0, 3))],
          ),
          child: Icon(Icons.admin_panel_settings_rounded, size: 20, color: p.btnInk),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('GimXSoft HQ', style: _display(17, p.ink)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: p.panel,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: p.border),
                    ),
                    child: Text('SUPER ADMIN', style: _mono(10.5, p.accent, weight: FontWeight.w600)),
                  ),
                ],
              ),
              Text(
                'Multi-Tenant Control Plane • v4.2',
                style: _mono(11, p.muted),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNavPills(_SaPalette p, {required bool wrapGrid}) {
    final items = [
      (_SaTab.overview, 'Overview & Admins'),
      (_SaTab.users, 'Active Users'),
      (_SaTab.payments, 'SaaS Payments'),
      (_SaTab.reports, 'Reports & Health'),
    ];

    Widget buildTabButton(_SaTab tab, String label) {
      final active = _activeTab == tab;
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _activeTab = tab),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: active
                ? BoxDecoration(
                    color: p.panel,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: p.border),
                    boxShadow: [BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 2))],
                  )
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                  ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: _sans(
                12,
                active ? p.ink : p.muted,
                weight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: wrapGrid
          ? Column(
              children: [
                Row(
                  children: [
                    Expanded(child: buildTabButton(items[0].$1, items[0].$2)),
                    const SizedBox(width: 6),
                    Expanded(child: buildTabButton(items[1].$1, items[1].$2)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: buildTabButton(items[2].$1, items[2].$2)),
                    const SizedBox(width: 6),
                    Expanded(child: buildTabButton(items[3].$1, items[3].$2)),
                  ],
                ),
              ],
            )
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              children: items.map((i) => buildTabButton(i.$1, i.$2)).toList(),
            ),
    );
  }

  Widget _buildHeaderActions(_SaPalette p, bool isLight, int adminCount) {
    final screenW = MediaQuery.of(context).size.width;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<SuperAdminThemeMode>(
          tooltip: 'Display Theme',
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: p.border),
          ),
          onSelected: (mode) {
            ref.read(superAdminThemeProvider.notifier).setTheme(mode);
            _showToast(mode == SuperAdminThemeMode.lightBlack
                ? 'Switched to Light Theme (Black Text)'
                : 'Switched to Dark Theme (Yellow Text)');
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              height: 28,
              child: Text('DISPLAY THEME', style: _mono(10, p.muted)),
            ),
            PopupMenuItem(
              value: SuperAdminThemeMode.darkYellow,
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: p.border),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: [0.5, 0.5],
                        colors: [Color(0xFF000000), Color(0xFFFACC15)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Dark (Yellow Text)', style: _sans(12, p.ink))),
                  if (!isLight) Icon(Icons.check, size: 16, color: p.ink),
                ],
              ),
            ),
            PopupMenuItem(
              value: SuperAdminThemeMode.lightBlack,
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: p.border),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: [0.5, 0.5],
                        colors: [Color(0xFFFFFFFF), Color(0xFF0A0A0A)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Light (Black Text)', style: _sans(12, p.ink))),
                  if (isLight) Icon(Icons.check, size: 16, color: p.ink),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: p.panel,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.border),
              boxShadow: [BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 2))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(isLight ? Icons.light_mode : Icons.dark_mode, size: 16, color: p.ink),
                if (screenW >= 640) ...[
                  const SizedBox(width: 6),
                  Text(isLight ? 'Light • Black' : 'Dark • Yellow', style: _sans(12, p.ink)),
                ],
                const SizedBox(width: 4),
                Icon(Icons.expand_more, size: 16, color: p.muted),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Export CSV',
          child: _SaSecondaryButton(
            p: p,
            icon: Icons.download_rounded,
            label: screenW >= 768 ? 'Export CSV' : '',
            onTap: () => _exportCsv(adminCount),
          ),
        ),
        const SizedBox(width: 8),
        _SaPrimaryButton(
          p: p,
          icon: Icons.person_add_alt_1_rounded,
          label: screenW >= 640 ? 'Onboard Admin' : 'Onboard',
          onTap: () => _openOnboardModal(p),
        ),
        const SizedBox(width: 8),
        _SaSecondaryButton(
          p: p,
          icon: Icons.logout_rounded,
          label: screenW >= 900 ? 'Sign Out' : '',
          onTap: () async {
            await ref.read(authProvider.notifier).logout();
            if (mounted) GoRouter.maybeOf(context)?.go('/login');
          },
        ),
      ],
    );
  }

  Widget _buildToastBanner(_SaPalette p, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.accent),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: p.accent),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: _sans(12, p.ink))),
          TextButton(
            onPressed: () => setState(() => _toastMessage = null),
            child: Text('Dismiss', style: _sans(12, p.muted)),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiStrip(_SaPalette p, SuperAdminKpis k) {
    final cards = [
      _SaKpiCard(
        p: p,
        title: 'Onboarded Admins',
        icon: Icons.apartment_rounded,
        iconColor: p.accent,
        value: _formatCommaInt(k.onboardedAdmins),
        delta: '+${k.newThisMonth} this month',
        deltaColor: p.emerald,
        subtext: '${k.paidCount} Paid • ${k.trialCount} Free Trial',
      ),
      _SaKpiCard(
        p: p,
        title: 'Total Active Users',
        icon: Icons.groups_rounded,
        iconColor: p.emerald,
        value: _formatCommaInt(k.totalActiveUsers),
        delta: '${_formatCommaInt(k.onFloorNow)} on floor',
        deltaColor: p.emerald,
        subtext: 'Across ${k.totalBranches} gym branch(es)',
      ),
      _SaKpiCard(
        p: p,
        title: 'Platform MRR',
        icon: Icons.payments_rounded,
        iconColor: p.accent,
        value: _formatInr(k.platformMrr),
        delta: '+${k.mrrGrowthPct.toStringAsFixed(1)}%',
        deltaColor: p.emerald,
        subtext: 'UPI AutoPay • Razorpay • NEFT',
      ),
      _SaKpiCard(
        p: p,
        title: 'Trial Conversion & SLA',
        icon: Icons.bolt_rounded,
        iconColor: p.amber,
        value: '${k.trialConversionPct.toStringAsFixed(1)}%',
        delta: '${k.uptimePct.toStringAsFixed(2)}% up',
        deltaColor: p.emerald,
        subtext: '${_formatCommaInt(k.messages24h)} FCM push msgs / 24h',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1024 ? 4 : (constraints.maxWidth >= 600 ? 2 : 1);
        if (cols == 4) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 16),
              ],
            ],
          );
        }
        if (cols == 2) {
          return Column(
            children: [
              Row(children: [Expanded(child: cards[0]), const SizedBox(width: 16), Expanded(child: cards[1])]),
              const SizedBox(height: 16),
              Row(children: [Expanded(child: cards[2]), const SizedBox(width: 16), Expanded(child: cards[3])]),
            ],
          );
        }
        return Column(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              cards[i],
              if (i < cards.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _buildOverviewTab(
    _SaPalette p,
    List<SuperAdminTenantItem> tenants,
    SuperAdminTenantItem? selected,
  ) {
    final tableCard = _buildTenantTableCard(p, tenants, selected);
    final inspectorCard = _buildInspectorCard(p, selected);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1024) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: tableCard),
              const SizedBox(width: 24),
              Expanded(flex: 4, child: inspectorCard),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tableCard,
            const SizedBox(height: 24),
            inspectorCard,
          ],
        );
      },
    );
  }

  Widget _buildTenantTableCard(
    _SaPalette p,
    List<SuperAdminTenantItem> tenants,
    SuperAdminTenantItem? selected,
  ) {
    return Container(
      decoration: _cardDecoration(p),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fullSearch = constraints.maxWidth < 560;
                return Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Onboarded Tenant Admins', style: _display(18, p.ink)),
                        const SizedBox(height: 2),
                        Text(
                          'Tap any admin to inspect branch quotas, active users, and billing status',
                          style: _sans(12, p.muted),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: fullSearch ? double.infinity : 240,
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: _sans(12, p.ink),
                        decoration: InputDecoration(
                          hintText: 'Search admin or gym...',
                          hintStyle: _sans(12, p.muted.withValues(alpha: 0.7)),
                          prefixIcon: Icon(Icons.search, size: 16, color: p.muted),
                          filled: true,
                          fillColor: p.bg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: p.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: p.accent),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 600) {
                if (tenants.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('No matching tenant admins found.', style: _sans(12, p.muted)),
                  );
                }
                return Column(
                  children: [
                    for (final t in tenants)
                      Material(
                        color: (selected?.id == t.id) ? p.panel.withValues(alpha: 0.85) : Colors.transparent,
                        child: InkWell(
                          onTap: () => setState(() => _selectedTenantId = t.id),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(t.adminName, style: _sans(13, p.ink, weight: FontWeight.w600)),
                                    ),
                                    const SizedBox(width: 8),
                                    _StatusBadge(p: p, status: t.status),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text('${t.gymName} • ${t.slug}', style: _mono(11, p.muted)),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    Text(t.planTier, style: _mono(11.5, p.accent)),
                                    Text('${_formatCommaInt(t.activeUsers)} users', style: _mono(11.5, p.ink)),
                                    Text('${_formatInr(t.mrr)}/mo', style: _mono(11.5, p.ink)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: math.max(620, constraints.maxWidth)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        color: p.panel,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            SizedBox(width: 250, child: Text('ADMIN & CLUB', style: _mono(11, p.muted))),
                            SizedBox(width: 120, child: Text('PLAN TIER', style: _mono(11, p.muted))),
                            SizedBox(width: 100, child: Text('ACTIVE USERS', style: _mono(11, p.muted))),
                            SizedBox(width: 90, child: Text('MRR', style: _mono(11, p.muted))),
                            SizedBox(width: 90, child: Text('STATUS', style: _mono(11, p.muted))),
                          ],
                        ),
                      ),
                      if (tenants.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('No matching tenant admins found.', style: _sans(12, p.muted)),
                        )
                      else
                        for (final t in tenants)
                          Material(
                            color: (selected?.id == t.id) ? p.panel.withValues(alpha: 0.75) : Colors.transparent,
                            child: InkWell(
                              onTap: () => setState(() => _selectedTenantId = t.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 250,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(t.adminName, style: _sans(12.5, p.ink, weight: FontWeight.w600)),
                                          Text(
                                            '${t.gymName} • ${t.slug}',
                                            style: _mono(11, p.muted),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: 120,
                                      child: Text(
                                        t.planTier,
                                        style: _mono(
                                          12,
                                          t.planTier.contains('Enterprise')
                                              ? p.accent
                                              : (t.planTier.contains('Trial') ? p.amber : p.ink),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 100,
                                      child: Text(_formatCommaInt(t.activeUsers), style: _mono(12, p.ink)),
                                    ),
                                    SizedBox(
                                      width: 90,
                                      child: Text(
                                        _formatInr(t.mrr),
                                        style: _mono(12, t.mrr == 0 ? p.muted : p.ink),
                                      ),
                                    ),
                                    SizedBox(width: 90, child: _StatusBadge(p: p, status: t.status)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInspectorCard(_SaPalette p, SuperAdminTenantItem? selected) {
    if (selected == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration(p),
        child: Text('Select a tenant admin to inspect details.', style: _sans(12, p.muted)),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.panel,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  child: Center(child: Text(selected.initials, style: _display(16, p.accent))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(selected.adminName, style: _display(16, p.ink)),
                      Text(
                        '${selected.gymName} (${selected.adminCode})',
                        style: _mono(11, p.muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(p: p, status: selected.status),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _InspectorBox(p: p, label: 'Email', value: selected.email, valueStyle: _mono(11, p.ink))),
              const SizedBox(width: 12),
              Expanded(
                  child: _InspectorBox(p: p, label: 'Phone / Contact', value: selected.phone, valueStyle: _mono(11, p.ink))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InspectorBox(
                  p: p,
                  label: 'Branches',
                  value: '${selected.branchesUsed} / ${selected.maxBranches}',
                  valueStyle: _mono(14, p.ink, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InspectorBox(
                  p: p,
                  label: 'Active Users',
                  value: _formatCommaInt(selected.activeUsers),
                  valueStyle: _mono(14, p.accent, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                _MetaRow(p: p, label: 'Onboarded', value: selected.onboardedDate, valueColor: p.ink),
                const SizedBox(height: 6),
                _MetaRow(
                  p: p,
                  label: 'Firebase Push (FCM)',
                  value: selected.pushGatewayStatus,
                  valueColor: selected.pushGatewayStatus.contains('Live') ? p.emerald : p.amber,
                ),
                const SizedBox(height: 6),
                _MetaRow(p: p, label: 'Turnstile Bridge', value: selected.gatewaysOnline, valueColor: p.ink),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SaSecondaryButton(
                  p: p,
                  label: 'Reset Key',
                  onTap: () => _resetKey(selected),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _toggleStatus(selected),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: selected.isActive
                            ? p.rose.withValues(alpha: 0.15)
                            : p.emerald.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected.isActive
                              ? p.rose.withValues(alpha: 0.4)
                              : p.emerald.withValues(alpha: 0.4),
                        ),
                        boxShadow: [BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 2))],
                      ),
                      child: Center(
                        child: Text(
                          selected.isActive ? 'Suspend Tenant' : 'Reactivate Tenant',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(12, selected.isActive ? p.rose : p.emerald, weight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActiveUsersTab(_SaPalette p, SuperAdminOverviewData data) {
    final k = data.kpis;
    final statCards = [
      _buildSimpleTelemetryCard(
        p,
        title: 'Live Floor Sessions (Now)',
        value: '${_formatCommaInt(k.liveFloorSessions)} members',
        subtext: 'Peak hour: 07:00 – 08:30 AM',
        valueColor: p.accent,
        subColor: p.emerald,
      ),
      _buildSimpleTelemetryCard(
        p,
        title: 'Daily Active Staff & Trainers',
        value: '${_formatCommaInt(k.dailyActiveCoaches)} coaches',
        subtext: '${k.workoutSplitsUpdatedToday} workout splits active today',
        valueColor: p.ink,
        subColor: p.muted,
      ),
      _buildSimpleTelemetryCard(
        p,
        title: 'RFID / QR Check-ins (24h)',
        value: '${_formatCommaInt(k.checkIns24h)} scans',
        subtext: 'Avg gate latency: 138ms',
        valueColor: p.ink,
        subColor: p.emerald,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 768) {
              return Row(
                children: [
                  Expanded(child: statCards[0]),
                  const SizedBox(width: 16),
                  Expanded(child: statCards[1]),
                  const SizedBox(width: 16),
                  Expanded(child: statCards[2]),
                ],
              );
            }
            return Column(
              children: [
                statCards[0],
                const SizedBox(height: 12),
                statCards[1],
                const SizedBox(height: 12),
                statCards[2],
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: _cardDecoration(p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Top Tenants by Active User Concurrency', style: _display(16, p.ink)),
              const SizedBox(height: 16),
              for (int i = 0; i < data.topConcurrencyTenants.length; i++) ...[
                _buildConcurrencyBar(p, data.topConcurrencyTenants[i], i),
                if (i < data.topConcurrencyTenants.length - 1) const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSimpleTelemetryCard(
    _SaPalette p, {
    required String title,
    required String value,
    required String subtext,
    required Color valueColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _sans(12, p.muted)),
          const SizedBox(height: 8),
          Text(value, style: _display(24, valueColor)),
          const SizedBox(height: 4),
          Text(subtext, style: _mono(11, subColor)),
        ],
      ),
    );
  }

  Widget _buildConcurrencyBar(_SaPalette p, SuperAdminConcurrencyItem item, int idx) {
    final barColor = idx == 0 ? p.accent : (idx == 1 ? p.emerald : p.amber);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${item.gymName} (${item.branchesUsed} branch${item.branchesUsed == 1 ? '' : 'es'})',
                style: _sans(12, p.ink),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text('${_formatCommaInt(item.activeUsers)} active', style: _mono(12, p.accent)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 8,
            color: p.bg,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (item.occupancyPercent / 100.0).clamp(0.08, 1.0),
              child: Container(color: barColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentsTab(_SaPalette p, SuperAdminOverviewData data) {
    return Container(
      decoration: _cardDecoration(p),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Platform SaaS Billing & Settlements', style: _display(16, p.ink)),
                    const SizedBox(height: 2),
                    Text(
                      'Recurring ₹2,000 Pro & Enterprise subscriptions, GST invoices, and overdue follow-ups',
                      style: _sans(12, p.muted),
                    ),
                  ],
                ),
                Text(
                  '${data.kpis.autoPayCollectionPct.toStringAsFixed(1)}% AutoPay Collection Rate',
                  style: _mono(12, p.emerald),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 600) {
                return Column(
                  children: [
                    for (final inv in data.invoices)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(inv.invoiceNumber, style: _mono(12.5, p.accent))),
                                _StatusBadge(p: p, status: inv.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(inv.tenantAndAdmin, style: _sans(12.5, p.ink, weight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${inv.channel} • ${_formatInr(inv.amountInclGst)}',
                                    style: _mono(11.5, p.muted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                inv.status.toLowerCase().contains('past')
                                    ? _SaSecondaryButton(
                                        p: p,
                                        label: 'Mark Settled',
                                        onTap: () => _settleInvoice(inv),
                                      )
                                    : TextButton(
                                        onPressed: () => _copyInvoiceReceipt(inv),
                                        child: Text('PDF', style: _sans(12, p.accent)),
                                      ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: math.max(895, constraints.maxWidth)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        color: p.panel,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            SizedBox(width: 110, child: Text('INVOICE', style: _mono(11, p.muted))),
                            SizedBox(width: 240, child: Text('TENANT & ADMIN', style: _mono(11, p.muted))),
                            SizedBox(width: 140, child: Text('CHANNEL', style: _mono(11, p.muted))),
                            SizedBox(width: 130, child: Text('AMOUNT (INCL. GST)', style: _mono(11, p.muted))),
                            SizedBox(width: 100, child: Text('STATUS', style: _mono(11, p.muted))),
                            SizedBox(width: 175, child: Align(alignment: Alignment.centerRight, child: Text('ACTION', style: _mono(11, p.muted)))),
                          ],
                        ),
                      ),
                      for (final inv in data.invoices)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
                          child: Row(
                            children: [
                              SizedBox(width: 110, child: Text(inv.invoiceNumber, style: _mono(12, p.accent))),
                              SizedBox(
                                width: 240,
                                child: Text(inv.tenantAndAdmin, style: _sans(12, p.ink), overflow: TextOverflow.ellipsis),
                              ),
                              SizedBox(width: 140, child: Text(inv.channel, style: _mono(12, p.muted))),
                              SizedBox(width: 130, child: Text(_formatInr(inv.amountInclGst), style: _mono(12, p.ink))),
                              SizedBox(width: 100, child: _StatusBadge(p: p, status: inv.status)),
                              SizedBox(
                                width: 175,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: inv.status.toLowerCase().contains('past')
                                      ? _SaSecondaryButton(
                                          p: p,
                                          label: 'Mark Settled',
                                          onTap: () => _settleInvoice(inv),
                                        )
                                      : TextButton(
                                          onPressed: () => _copyInvoiceReceipt(inv),
                                          child: Text('PDF', style: _sans(12, p.accent)),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildReportsTab(_SaPalette p, SuperAdminOverviewData data) {
    final revenueCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Revenue & Tenant Growth (Q4)', style: _display(16, p.ink)),
          const SizedBox(height: 16),
          Container(
            height: 150,
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < data.revenueGrowth.length; i++) ...[
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: (92.0 * data.revenueGrowth[i].barRatio).clamp(24.0, 96.0),
                          decoration: BoxDecoration(
                            color: p.accent.withValues(alpha: (0.4 + (i * 0.2)).clamp(0.4, 1.0)),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          data.revenueGrowth[i].label,
                          style: _mono(10, i == data.revenueGrowth.length - 1 ? p.ink : p.muted),
                        ),
                      ],
                    ),
                  ),
                  if (i < data.revenueGrowth.length - 1) const SizedBox(width: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final healthCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Infrastructure & API Health', style: _display(16, p.ink)),
          const SizedBox(height: 12),
          for (int i = 0; i < data.healthChecks.length; i++) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.panel,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      data.healthChecks[i].serviceName,
                      style: _sans(12, p.ink),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      data.healthChecks[i].metricText,
                      textAlign: TextAlign.right,
                      style: _mono(12, data.healthChecks[i].isHealthy ? p.emerald : p.rose),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (i < data.healthChecks.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: revenueCard),
              const SizedBox(width: 24),
              Expanded(child: healthCard),
            ],
          );
        }
        return Column(
          children: [
            revenueCard,
            const SizedBox(height: 24),
            healthCard,
          ],
        );
      },
    );
  }
}

class _SaKpiCard extends StatelessWidget {
  final _SaPalette p;
  final String title;
  final IconData icon;
  final Color iconColor;
  final String value;
  final String delta;
  final Color deltaColor;
  final String subtext;

  const _SaKpiCard({
    required this.p,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.delta,
    required this.deltaColor,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 1)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: p.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 18, color: iconColor),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(value, style: GoogleFonts.spaceGrotesk(fontSize: 28, fontWeight: FontWeight.w700, color: p.ink)),
              Text(delta, style: GoogleFonts.jetBrainsMono(fontSize: 12, color: deltaColor)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtext, style: GoogleFonts.jetBrainsMono(fontSize: 11, color: p.muted)),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final _SaPalette p;
  final String status;

  const _StatusBadge({required this.p, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final Color c;
    if (s.contains('past') || s.contains('suspend')) {
      c = p.rose;
    } else if (s.contains('trial') || s.contains('left')) {
      c = p.amber;
    } else {
      c = p.emerald;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          status,
          style: GoogleFonts.jetBrainsMono(fontSize: 11, fontWeight: FontWeight.w500, color: c),
        ),
      ),
    );
  }
}

class _InspectorBox extends StatelessWidget {
  final _SaPalette p;
  final String label;
  final String value;
  final TextStyle valueStyle;

  const _InspectorBox({
    required this.p,
    required this.label,
    required this.value,
    required this.valueStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 11, color: p.muted)),
          const SizedBox(height: 4),
          Text(value, style: valueStyle, overflow: TextOverflow.ellipsis, maxLines: 2),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final _SaPalette p;
  final String label;
  final String value;
  final Color valueColor;

  const _MetaRow({
    required this.p,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: GoogleFonts.inter(fontSize: 12, color: p.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.jetBrainsMono(fontSize: 12, color: valueColor),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _SaPrimaryButton extends StatelessWidget {
  final _SaPalette p;
  final IconData? icon;
  final String label;
  final VoidCallback onTap;

  const _SaPrimaryButton({
    required this.p,
    this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: p.btnBg,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [BoxShadow(color: p.primaryBevel, offset: const Offset(0, 3))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: p.btnInk),
                const SizedBox(width: 6),
              ],
              if (label.isNotEmpty)
                Flexible(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: p.btnInk),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaSecondaryButton extends StatelessWidget {
  final _SaPalette p;
  final IconData? icon;
  final String label;
  final VoidCallback onTap;

  const _SaSecondaryButton({
    required this.p,
    this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: p.panel,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border),
            boxShadow: [BoxShadow(color: p.secondaryBevel, offset: const Offset(0, 2))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: p.ink),
                if (label.isNotEmpty) const SizedBox(width: 6),
              ],
              if (label.isNotEmpty)
                Flexible(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: p.ink),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
