import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_constants.dart';

final memberPortalOverviewProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.memberPortalOverview);
  return Map<String, dynamic>.from(res.data as Map);
});

final memberPortalWorkoutsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.memberPortalWorkouts);
  return (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
});

final memberPortalWorkoutDetailProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('${ApiConstants.memberPortalWorkouts}/$id');
  return Map<String, dynamic>.from(res.data as Map);
});

final memberPortalMembershipProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.memberPortalMembership);
  return (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
});

final memberPortalPaymentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.memberPortalPayments);
  return (res.data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
});

final memberPortalProgressProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get(ApiConstants.memberPortalProgress);
  return Map<String, dynamic>.from(res.data as Map);
});
