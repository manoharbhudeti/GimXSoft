import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_badge.dart';
import 'providers/notification_provider.dart';
import 'widgets/campaign_builder.dart';

class NotificationCampaignsTab extends ConsumerWidget {
  const NotificationCampaignsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaignsAsync = ref.watch(notificationCampaignsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Broadcast Push Campaigns',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Target dynamic CRM member segments across Android, iOS & Web in 500-device FCM multicast batches.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                    ),
                  ],
                ),
              ),
              AppButton(
                text: 'Create Campaign',
                icon: Icons.add_rounded,
                variant: ButtonVariant.primary,
                onPressed: () => showDialog(context: context, builder: (_) => const CampaignBuilderDialog()),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: campaignsAsync.buildStateWidget(
              context,
              isEmpty: (list) => list.isEmpty,
              emptyWidget: EmptyStateWidget(
                icon: Icons.campaign_outlined,
                title: 'No broadcast campaigns yet',
                description: 'Create a campaign targeting active members, expiring memberships, or inactive members.',
                actionText: 'Create First Campaign',
                onAction: () => showDialog(context: context, builder: (_) => const CampaignBuilderDialog()),
              ),
              onRetry: () => ref.invalidate(notificationCampaignsProvider),
              onData: (campaigns) => ListView.separated(
                itemCount: campaigns.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, idx) {
                  final c = campaigns[idx];
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.card(isDark),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      border: Border.all(color: AppColors.border(isDark)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                  Text('Segment: ${c.audienceSegment} • Deep link: ${c.deepLink ?? "/member/notifications"}',
                                      style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark))),
                                ],
                              ),
                            ),
                            StatusBadge(status: c.status),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(c.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark))),
                        Text(c.body, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark))),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _StatChip('Members', '${c.totalRecipients}', isDark),
                            _StatChip('Devices', '${c.targetedDevicesCount}', isDark),
                            _StatChip('Accepted FCM', '${c.acceptedByFcmCount}', isDark, color: AppColors.success),
                            _StatChip('Failed', '${c.failedCount}', isDark, color: AppColors.error),
                            _StatChip('Invalid Tokens', '${c.invalidTokenCount}', isDark, color: AppColors.warning),
                            _StatChip('Suppressed', '${c.suppressedCount}', isDark),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (c.status == 'Scheduled' || c.status == 'Processing')
                              AppButton(
                                text: 'Pause',
                                size: ButtonSize.sm,
                                variant: ButtonVariant.secondary,
                                onPressed: () => _runAction(ref, c.id, 'pause'),
                              ),
                            if (c.status == 'Paused' || c.status == 'PartiallyFailed')
                              AppButton(
                                text: 'Resume / Retry',
                                size: ButtonSize.sm,
                                variant: ButtonVariant.secondary,
                                onPressed: () => _runAction(ref, c.id, 'resume'),
                              ),
                            if (c.status != 'Completed' && c.status != 'Cancelled')
                              AppButton(
                                text: 'Cancel',
                                size: ButtonSize.sm,
                                variant: ButtonVariant.ghost,
                                onPressed: () => _runAction(ref, c.id, 'cancel'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runAction(WidgetRef ref, String id, String action) async {
    try {
      await ref.read(notificationActionProvider).campaignAction(id, action);
      ref.read(feedbackManagerProvider(ref)).showSuccess('Campaign $action completed.');
    } catch (e) {
      ref.read(feedbackManagerProvider(ref)).showError('Failed to $action campaign: $e');
    }
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final Color? color;

  const _StatChip(this.label, this.value, this.isDark, {this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.raised(isDark),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border(isDark)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color ?? AppColors.textPrimary(isDark)),
      ),
    );
  }
}
