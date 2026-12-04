import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/states/feedback/app_feedback_manager.dart';
import '../../../core/states/feedback/app_state_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_badge.dart';
import '../notifications/providers/notification_provider.dart';

class MemberNotificationsView extends ConsumerWidget {
  const MemberNotificationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(notificationHistoryProvider);
    final prefsAsync = ref.watch(myNotificationPreferencesProvider);
    final devicesAsync = ref.watch(notificationDevicesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notification History & Preferences',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
              ),
              const SizedBox(height: 16),

              // Preferences Card
              Material(
                color: AppColors.card(isDark),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                  side: BorderSide(color: AppColors.border(isDark)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: prefsAsync.buildStateWidget(
                  context,
                  onRetry: () => ref.invalidate(myNotificationPreferencesProvider),
                  onData: (pref) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Push Preferences', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('All Push Notifications'),
                        value: pref.pushEnabled,
                        onChanged: (v) => _savePrefs(ref, {
                          'pushEnabled': v,
                          'workoutRemindersEnabled': pref.workoutRemindersEnabled,
                          'membershipAlertsEnabled': pref.membershipAlertsEnabled,
                          'paymentReceiptsEnabled': pref.paymentReceiptsEnabled,
                          'promotionalCampaignsEnabled': pref.promotionalCampaignsEnabled,
                          'fitnessProgressEnabled': pref.fitnessProgressEnabled,
                          'trainerUpdatesEnabled': pref.trainerUpdatesEnabled,
                        }),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Workout Reminders (Daily 06:00 AM & 30m Alerts)'),
                        value: pref.workoutRemindersEnabled,
                        onChanged: (v) => _savePrefs(ref, {
                          'pushEnabled': pref.pushEnabled,
                          'workoutRemindersEnabled': v,
                          'membershipAlertsEnabled': pref.membershipAlertsEnabled,
                          'paymentReceiptsEnabled': pref.paymentReceiptsEnabled,
                          'promotionalCampaignsEnabled': pref.promotionalCampaignsEnabled,
                          'fitnessProgressEnabled': pref.fitnessProgressEnabled,
                          'trainerUpdatesEnabled': pref.trainerUpdatesEnabled,
                        }),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Membership Expiry & Renewal Alerts'),
                        value: pref.membershipAlertsEnabled,
                        onChanged: (v) => _savePrefs(ref, {
                          'pushEnabled': pref.pushEnabled,
                          'workoutRemindersEnabled': pref.workoutRemindersEnabled,
                          'membershipAlertsEnabled': v,
                          'paymentReceiptsEnabled': pref.paymentReceiptsEnabled,
                          'promotionalCampaignsEnabled': pref.promotionalCampaignsEnabled,
                          'fitnessProgressEnabled': pref.fitnessProgressEnabled,
                          'trainerUpdatesEnabled': pref.trainerUpdatesEnabled,
                        }),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Payment Receipts'),
                        value: pref.paymentReceiptsEnabled,
                        onChanged: (v) => _savePrefs(ref, {
                          'pushEnabled': pref.pushEnabled,
                          'workoutRemindersEnabled': pref.workoutRemindersEnabled,
                          'membershipAlertsEnabled': pref.membershipAlertsEnabled,
                          'paymentReceiptsEnabled': v,
                          'promotionalCampaignsEnabled': pref.promotionalCampaignsEnabled,
                          'fitnessProgressEnabled': pref.fitnessProgressEnabled,
                          'trainerUpdatesEnabled': pref.trainerUpdatesEnabled,
                        }),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Promotional & Club Campaigns'),
                        value: pref.promotionalCampaignsEnabled,
                        onChanged: (v) => _savePrefs(ref, {
                          'pushEnabled': pref.pushEnabled,
                          'workoutRemindersEnabled': pref.workoutRemindersEnabled,
                          'membershipAlertsEnabled': pref.membershipAlertsEnabled,
                          'paymentReceiptsEnabled': pref.paymentReceiptsEnabled,
                          'promotionalCampaignsEnabled': v,
                          'fitnessProgressEnabled': pref.fitnessProgressEnabled,
                          'trainerUpdatesEnabled': pref.trainerUpdatesEnabled,
                        }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Registered Devices Summary
              devicesAsync.whenOrNull(
                    data: (devices) => devices.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Material(
                              color: AppColors.card(isDark),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                                side: BorderSide(color: AppColors.border(isDark)),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('My Registered Devices (${devices.length})',
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                    const SizedBox(height: 6),
                                    ...devices.map((d) => ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          title: Text('${d.platform} • ${d.deviceLabel ?? d.deviceIdentifier}'),
                                          subtitle: Text('Token: ${d.maskedToken}'),
                                          trailing: StatusBadge(status: d.isActive ? 'Active' : 'Revoked'),
                                        )),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ) ??
                  const SizedBox.shrink(),

              // Notification History with Deep Link Tap
              Text('Recent Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
              const SizedBox(height: 10),
              historyAsync.buildStateWidget(
                context,
                isEmpty: (list) => list.isEmpty,
                emptyWidget: const EmptyStateWidget(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications received yet',
                  description: 'Notifications from your gym will show up here.',
                ),
                onRetry: () => ref.invalidate(notificationHistoryProvider),
                onData: (items) => Column(
                  children: items.map((n) {
                    return Card(
                      color: AppColors.card(isDark),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(n.title, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                        subtitle: Text(
                          '${n.body}\nStatus: ${n.status} • ${n.deepLink ?? "/member/notifications"}',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, color: AppColors.textMuted(isDark)),
                        onTap: () async {
                          await ref.read(notificationActionProvider).markNotificationRead(n.id);
                          final target = (n.deepLink != null && n.deepLink!.startsWith('/member'))
                              ? n.deepLink!
                              : '/member';
                          if (context.mounted) context.go(target);
                        },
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

  Future<void> _savePrefs(WidgetRef ref, Map<String, dynamic> payload) async {
    try {
      await ref.read(notificationActionProvider).updatePreferences(payload);
      ref.read(feedbackManagerProvider(ref)).showSuccess('Notification preferences updated.');
    } catch (e) {
      ref.read(feedbackManagerProvider(ref)).showError('Could not save preferences: $e');
    }
  }
}
