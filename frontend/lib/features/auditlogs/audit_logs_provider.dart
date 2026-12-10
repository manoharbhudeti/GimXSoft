import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_constants.dart';
import 'audit_logs_models.dart';

class AuditLogActionFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? a) => state = a;
}

final auditLogActionFilterProvider = NotifierProvider<AuditLogActionFilterNotifier, String?>(AuditLogActionFilterNotifier.new);

class AuditLogEntityFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? e) => state = e;
}

final auditLogEntityFilterProvider = NotifierProvider<AuditLogEntityFilterNotifier, String?>(AuditLogEntityFilterNotifier.new);

final auditLogsListProvider = FutureProvider.autoDispose<List<AuditLogModel>>((ref) async {
  final client = ref.watch(apiClientProvider);
  final actionFilter = ref.watch(auditLogActionFilterProvider);
  final entityFilter = ref.watch(auditLogEntityFilterProvider);

  final queryParams = <String, dynamic>{
    'pageSize': 100,
  };
  if (actionFilter != null && actionFilter != 'All') {
    queryParams['action'] = actionFilter;
  }
  if (entityFilter != null && entityFilter != 'All') {
    queryParams['entityName'] = entityFilter;
  }

  final response = await client.dio.get(
    ApiConstants.auditLogs,
    queryParameters: queryParams,
  );

  return (response.data as List)
      .map((item) => AuditLogModel.fromJson(item as Map<String, dynamic>))
      .toList();
});

class AuditLogsActions {
  final ApiClient _client;
  final Ref _ref;

  AuditLogsActions(this._client, this._ref);

  Future<bool> createManualLog(String action, String entityName, String entityId, String details) async {
    try {
      await _client.dio.post(
        ApiConstants.auditLogs,
        data: {
          'action': action,
          'entityName': entityName,
          'entityId': entityId,
          'details': details,
        },
      );
      _ref.invalidate(auditLogsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> exportCsv() async {
    try {
      final res = await _client.dio.get(ApiConstants.auditLogsExport);
      return res.data.toString();
    } catch (_) {
      return null;
    }
  }
}

final auditLogsActionsProvider = Provider<AuditLogsActions>((ref) {
  final client = ref.watch(apiClientProvider);
  return AuditLogsActions(client, ref);
});
