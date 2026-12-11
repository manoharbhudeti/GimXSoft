import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_constants.dart';
import '../../auth/auth_provider.dart';
import '../super_admin_models.dart';

enum SuperAdminThemeMode { darkYellow, lightBlack }

class SuperAdminThemeNotifier extends Notifier<SuperAdminThemeMode> {
  static const _prefKey = 'gimx_sa_theme';

  @override
  SuperAdminThemeMode build() {
    _loadSaved();
    return SuperAdminThemeMode.darkYellow;
  }

  Future<void> _loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'light') {
        state = SuperAdminThemeMode.lightBlack;
      } else if (saved == 'dark') {
        state = SuperAdminThemeMode.darkYellow;
      }
    } catch (_) {}
  }

  Future<void> setTheme(SuperAdminThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode == SuperAdminThemeMode.lightBlack ? 'light' : 'dark');
    } catch (_) {}
  }
}

final superAdminThemeProvider =
    NotifierProvider<SuperAdminThemeNotifier, SuperAdminThemeMode>(SuperAdminThemeNotifier.new);

final superAdminOverviewProvider = FutureProvider<SuperAdminOverviewData>((ref) async {
  ref.watch(authProvider.select((s) => '${s.isAuthenticated}:${s.user?.id}'));
  final dio = ref.watch(apiClientProvider).dio;
  final res = await dio.get(ApiConstants.superAdminOverview);
  return SuperAdminOverviewData.fromJson(Map<String, dynamic>.from(res.data));
});

class SuperAdminActionController {
  final Ref _ref;
  SuperAdminActionController(this._ref);

  Dio get _dio => _ref.read(apiClientProvider).dio;

  Future<({String message, String? newTenantId})> onboardTenant({
    required String adminName,
    required String clubName,
    required String adminEmail,
    required String phone,
    required String planTier,
  }) async {
    final res = await _dio.post(
      ApiConstants.superAdminTenants,
      data: {
        'adminName': adminName,
        'clubName': clubName,
        'adminEmail': adminEmail,
        'phone': phone,
        'planTier': planTier,
      },
    );
    _ref.invalidate(superAdminOverviewProvider);
    final data = Map<String, dynamic>.from(res.data);
    final tenant = data['tenant'] as Map<String, dynamic>?;
    return (
      message: data['message']?.toString() ?? 'Onboarded tenant.',
      newTenantId: tenant?['id']?.toString(),
    );
  }

  Future<String> toggleTenantStatus(String tenantId) async {
    final res = await _dio.post('${ApiConstants.superAdminTenants}/$tenantId/toggle-status');
    _ref.invalidate(superAdminOverviewProvider);
    return res.data['message']?.toString() ?? 'Tenant status updated.';
  }

  Future<String> resetTenantKey(String tenantId) async {
    final res = await _dio.post('${ApiConstants.superAdminTenants}/$tenantId/reset-key');
    return res.data['message']?.toString() ?? 'Access key reset.';
  }

  Future<String> settleInvoice(String invoiceId) async {
    final res = await _dio.post('${ApiConstants.superAdminInvoices}/$invoiceId/settle');
    _ref.invalidate(superAdminOverviewProvider);
    return res.data['message']?.toString() ?? 'Invoice marked as Settled.';
  }

  Future<String> fetchCsvExport() async {
    final res = await _dio.get<String>(
      ApiConstants.superAdminExportCsv,
      options: Options(responseType: ResponseType.plain),
    );
    return res.data ?? '';
  }
}

final superAdminActionsProvider = Provider<SuperAdminActionController>((ref) {
  return SuperAdminActionController(ref);
});
