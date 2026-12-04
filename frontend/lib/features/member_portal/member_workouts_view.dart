import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/states/feedback/app_state_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_badge.dart';
import 'providers/member_portal_provider.dart';

class MemberWorkoutsView extends ConsumerWidget {
  final String? workoutScheduleId;
  const MemberWorkoutsView({super.key, this.workoutScheduleId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (workoutScheduleId != null && workoutScheduleId!.isNotEmpty) {
      final detailAsync = ref.watch(memberPortalWorkoutDetailProvider(workoutScheduleId!));
      return SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: detailAsync.buildStateWidget(
              context,
              onRetry: () => ref.invalidate(memberPortalWorkoutDetailProvider(workoutScheduleId!)),
              onData: (item) => Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.card(isDark),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  border: Border.all(color: AppColors.border(isDark)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () => context.go('/member/workouts'),
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('All Workouts'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item['routineTitle']?.toString() ?? 'Workout Routine',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item['dayOfWeek']} • Scheduled: ${item['scheduledDeliveryTime']} • Coach: ${item['assignedTrainerName'] ?? "Assigned Trainer"}',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                    ),
                    const SizedBox(height: 16),
                    if (item['trainerNotes'] != null)
                      Text('Coach Notes: ${item['trainerNotes']}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(isDark))),
                    const SizedBox(height: 12),
                    Text(
                      'Prescription JSON / Exercises:\n${item['exercisesJson'] ?? "[]"}',
                      style: TextStyle(fontSize: 12, color: AppColors.textPrimary(isDark)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final workoutsAsync = ref.watch(memberPortalWorkoutsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My Assigned Workouts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
              const SizedBox(height: 14),
              workoutsAsync.buildStateWidget(
                context,
                isEmpty: (list) => list.isEmpty,
                emptyWidget: const EmptyStateWidget(
                  icon: Icons.fitness_center_rounded,
                  title: 'No workouts assigned yet',
                  description: 'Ask your trainer to assign your weekly workout routine.',
                ),
                onRetry: () => ref.invalidate(memberPortalWorkoutsProvider),
                onData: (list) => Column(
                  children: list.map((w) {
                    return Card(
                      color: AppColors.card(isDark),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(w['routineTitle']?.toString() ?? 'Workout Split',
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                        subtitle: Text('${w['dayOfWeek']} • ${w['scheduledDeliveryTime']}',
                            style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark))),
                        trailing: StatusBadge(status: w['isRestDay'] == true ? 'Rest Day' : 'Active'),
                        onTap: () => context.go('/member/workouts/${w['id']}'),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
