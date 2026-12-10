import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_constants.dart';
import '../auth/auth_provider.dart';
import 'leads_models.dart';

class LeadSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String q) => state = q;
}

final leadSearchQueryProvider = NotifierProvider<LeadSearchQueryNotifier, String>(LeadSearchQueryNotifier.new);

class LeadStageFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? s) => state = s;
}

final leadStageFilterProvider = NotifierProvider<LeadStageFilterNotifier, String?>(LeadStageFilterNotifier.new);

final leadsListProvider = FutureProvider.autoDispose<List<LeadModel>>((ref) async {
  final client = ref.watch(apiClientProvider);
  final authState = ref.watch(authProvider);
  final searchQuery = ref.watch(leadSearchQueryProvider);
  final stageFilter = ref.watch(leadStageFilterProvider);

  final queryParams = <String, dynamic>{};
  if (authState.selectedBranch?.id != null) {
    queryParams['branchId'] = authState.selectedBranch!.id;
  }
  if (searchQuery.isNotEmpty) {
    queryParams['search'] = searchQuery;
  }
  if (stageFilter != null && stageFilter != 'All') {
    queryParams['stage'] = stageFilter;
  }

  final response = await client.dio.get(
    ApiConstants.leads,
    queryParameters: queryParams,
  );

  return (response.data as List)
      .map((item) => LeadModel.fromJson(item as Map<String, dynamic>))
      .toList();
});

final leadDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  final client = ref.watch(apiClientProvider);
  final response = await client.dio.get('${ApiConstants.leads}/$id');
  return response.data as Map<String, dynamic>;
});

class LeadsActions {
  final ApiClient _client;
  final Ref _ref;

  LeadsActions(this._client, this._ref);

  Future<bool> createLead(Map<String, dynamic> data) async {
    try {
      await _client.dio.post(ApiConstants.leads, data: data);
      _ref.invalidate(leadsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateLead(String id, Map<String, dynamic> data) async {
    try {
      await _client.dio.put('${ApiConstants.leads}/$id', data: data);
      _ref.invalidate(leadsListProvider);
      _ref.invalidate(leadDetailProvider(id));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateLeadStage(String id, String stage, {String? note}) async {
    try {
      await _client.dio.put(
        '${ApiConstants.leads}/$id/stage',
        data: {'stage': stage, 'note': note},
      );
      _ref.invalidate(leadsListProvider);
      _ref.invalidate(leadDetailProvider(id));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addActivity(String id, String activityType, String description) async {
    try {
      await _client.dio.post(
        '${ApiConstants.leads}/$id/activity',
        data: {'activityType': activityType, 'description': description},
      );
      _ref.invalidate(leadDetailProvider(id));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> convertLead(String id, {String? initialPlanId, String? branchId, String? emergencyContact, String? emergencyPhone, String? address}) async {
    try {
      await _client.dio.post(
        '${ApiConstants.leads}/$id/convert',
        data: {
          'initialPlanId': initialPlanId,
          'branchId': branchId,
          'emergencyContactName': emergencyContact,
          'emergencyContactPhone': emergencyPhone,
          'address': address,
        },
      );
      _ref.invalidate(leadsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteLead(String id) async {
    try {
      await _client.dio.delete('${ApiConstants.leads}/$id');
      _ref.invalidate(leadsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> submitPublicInquiry(Map<String, dynamic> data) async {
    try {
      await _client.dio.post(ApiConstants.publicInquiry, data: data);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final leadsActionsProvider = Provider<LeadsActions>((ref) {
  final client = ref.watch(apiClientProvider);
  return LeadsActions(client, ref);
});
