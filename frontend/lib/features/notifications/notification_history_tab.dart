import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_badge.dart';
import 'providers/notification_provider.dart';

class NotificationHistoryTab extends ConsumerStatefulWidget {
  const NotificationHistoryTab({super.key});

  @override
  ConsumerState<NotificationHistoryTab> createState() => _NotificationHistoryTabState();
}

class _NotificationHistoryTabState extends ConsumerState<NotificationHistoryTab> {
  String _statusFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(notificationHistoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const statuses = ['ALL', 'AcceptedByFCM', 'Queued', 'RetryScheduled', 'Failed', 'InvalidToken', 'Cancelled'];

    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: statuses.map((s) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s, style: const TextStyle(fontSize: 11)),
                    selected: _statusFilter == s,
                    onSelected: (_) => setState(() => _statusFilter = s),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: historyAsync.buildStateWidget(
              context,
              isEmpty: (list) => list.isEmpty,
              emptyWidget: const EmptyStateWidget(
                icon: Icons.history_rounded,
                title: 'No notification history yet',
                description: 'Push notifications dispatched from individual sends, campaigns, or automations appear here.',
              ),
              onRetry: () => ref.invalidate(notificationHistoryProvider),
              onData: (items) {
                final filtered = _statusFilter == 'ALL'
                    ? items
                    : items.where((x) => x.status == _statusFilter).toList();

                if (filtered.isEmpty) {
                  return Center(child: Text('No records with status $_statusFilter.', style: TextStyle(color: AppColors.textMuted(isDark))));
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final m = filtered[idx];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.card(isDark),
                        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                        border: Border.all(color: AppColors.border(isDark)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.memberName} • ${m.title}',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                const SizedBox(height: 3),
                                Text(m.body, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark))),
                                const SizedBox(height: 4),
                                Text(
                                  'Category: ${m.category} • Platform: ${m.devicePlatform ?? "N/A"} • Retries: ${m.retryCount}${m.fcmMessageId != null ? " • FCM ID: ${m.fcmMessageId}" : ""}',
                                  style: TextStyle(fontSize: 10, color: AppColors.textMuted(isDark)),
                                ),
                                if (m.failureReason != null)
                                  Text('Reason: ${m.failureReason}', style: const TextStyle(fontSize: 11, color: AppColors.error)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          StatusBadge(status: m.status),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
