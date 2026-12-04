import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_badge.dart';
import 'providers/notification_provider.dart';

class NotificationDevicesTab extends ConsumerStatefulWidget {
  const NotificationDevicesTab({super.key});

  @override
  ConsumerState<NotificationDevicesTab> createState() => _NotificationDevicesTabState();
}

class _NotificationDevicesTabState extends ConsumerState<NotificationDevicesTab> {
  String _platformFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(notificationDevicesProvider);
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
                      'Registered FCM Member Devices',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Raw FCM registration tokens are redacted at the API boundary for device security.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                    ),
                  ],
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All')),
                  ButtonSegment(value: 'Android', label: Text('Android')),
                  ButtonSegment(value: 'iOS', label: Text('iOS')),
                  ButtonSegment(value: 'Web', label: Text('Web')),
                ],
                selected: {_platformFilter},
                onSelectionChanged: (v) => setState(() => _platformFilter = v.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: devicesAsync.buildStateWidget(
              context,
              isEmpty: (list) => list.isEmpty,
              emptyWidget: const EmptyStateWidget(
                icon: Icons.devices_other_rounded,
                title: 'No registered member devices yet',
                description: 'Members register devices automatically when logging into the Member Companion App and granting push permission.',
              ),
              onRetry: () => ref.invalidate(notificationDevicesProvider),
              onData: (devices) {
                final filtered = _platformFilter == 'ALL'
                    ? devices
                    : devices.where((d) => d.platform.toLowerCase() == _platformFilter.toLowerCase()).toList();

                if (filtered.isEmpty) {
                  return Center(child: Text('No $_platformFilter devices registered.', style: TextStyle(color: AppColors.textMuted(isDark))));
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final d = filtered[idx];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.card(isDark),
                        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                        border: Border.all(color: AppColors.border(isDark)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            d.platform == 'Android'
                                ? Icons.android_rounded
                                : (d.platform == 'iOS' ? Icons.phone_iphone_rounded : Icons.language_rounded),
                            size: 24,
                            color: d.isActive ? AppColors.success : AppColors.textMuted(isDark),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${d.memberName} • ${d.deviceLabel ?? d.platform}',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Platform: ${d.platform} • Token: ${d.maskedToken} • Permission: ${d.notificationPermissionGranted ? "Granted" : "Revoked"}',
                                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary(isDark)),
                                ),
                                if (d.invalidationReason != null)
                                  Text('Invalidation: ${d.invalidationReason}', style: const TextStyle(fontSize: 11, color: AppColors.error)),
                              ],
                            ),
                          ),
                          StatusBadge(status: d.isActive ? 'Active' : 'InvalidToken'),
                          const SizedBox(width: 8),
                          if (d.isActive)
                            AppButton(
                              text: 'Revoke',
                              size: ButtonSize.sm,
                              variant: ButtonVariant.ghost,
                              onPressed: () => ConfirmDialog.show(
                                context,
                                title: 'Deregister Member Device',
                                message: 'Deactivate ${d.platform} push registration for ${d.memberName}?',
                                isDestructive: true,
                                confirmText: 'Revoke',
                                onConfirm: () async {
                                  await ref.read(notificationActionProvider).deregisterDevice(d.id);
                                  ref.read(feedbackManagerProvider(ref)).showSuccess('Device deregistered.');
                                },
                              ),
                            ),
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
