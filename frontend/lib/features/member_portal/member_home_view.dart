import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/api_client.dart';
import '../../../core/states/feedback/app_feedback_manager.dart';
import '../../../core/states/feedback/app_state_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/metric_card.dart';
import '../notifications/providers/notification_provider.dart';
import '../notifications/services/firebase_messaging_service.dart';
import 'providers/member_portal_provider.dart';

class MemberHomeView extends ConsumerStatefulWidget {
  const MemberHomeView({super.key});

  @override
  ConsumerState<MemberHomeView> createState() => _MemberHomeViewState();
}

class _MemberHomeViewState extends ConsumerState<MemberHomeView> {
  bool _registeringPush = false;
  String? _statusMessage;

  Future<void> _enablePushNotifications() async {
    setState(() {
      _registeringPush = true;
      _statusMessage = null;
    });

    final outcome = await FirebaseMessagingService.requestPermissionAndRegister(
      apiClient: ref.read(apiClientProvider),
      onForegroundNotification: (title, body, deepLink) {
        if (!mounted) return;
        ref.read(feedbackManagerProvider(ref)).showInfo('$title: $body');
      },
      onDeepLinkOpened: (link) {
        if (mounted && link.startsWith('/')) {
          context.go(link);
        }
      },
    );

    if (!mounted) return;
    setState(() {
      _registeringPush = false;
      _statusMessage = outcome.message;
    });

    if (outcome.success) {
      ref.invalidate(memberPortalOverviewProvider);
      ref.invalidate(notificationDevicesProvider);
      ref.read(feedbackManagerProvider(ref)).showSuccess(outcome.message);
    } else {
      ref.read(feedbackManagerProvider(ref)).showWarning(outcome.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(memberPortalOverviewProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: overviewAsync.buildStateWidget(
            context,
            onRetry: () => ref.invalidate(memberPortalOverviewProvider),
            onData: (data) {
              final fullName = data['fullName']?.toString() ?? 'Athlete';
              final activePlan = data['activePlanName']?.toString() ?? 'Active Plan';
              final daysLeft = (data['daysRemaining'] as num?)?.toInt() ?? 0;
              final activeWorkouts = (data['activeWorkoutsCount'] as num?)?.toInt() ?? 0;
              final unreadCount = (data['unreadNotificationsCount'] as num?)?.toInt() ?? 0;
              final activeDevices = (data['activeDevicesCount'] as num?)?.toInt() ?? 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back, $fullName',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${data['memberCode']} • ${data['branchName']}',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted(isDark)),
                  ),
                  const SizedBox(height: 20),

                  // Notification Permission Onboarding Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.card(isDark),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                      border: Border.all(color: activeDevices > 0 ? AppColors.success.withOpacity(0.5) : primary),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              activeDevices > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                              color: activeDevices > 0 ? AppColors.success : primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                activeDevices > 0
                                    ? 'Push Notifications Active ($activeDevices device registered)'
                                    : 'Enable Firebase Push Notifications',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          activeDevices > 0
                              ? 'Your device receives daily 06:00 AM workout splits, expiry reminders, and payment receipts.'
                              : 'Grant notification permission on this device to receive real-time workout reminders, membership alerts, and payment confirmations.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                        ),
                        if (_statusMessage != null) ...[
                          const SizedBox(height: 8),
                          Text(_statusMessage!, style: TextStyle(fontSize: 12, color: primary)),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            AppButton(
                              text: activeDevices > 0 ? 'Refresh Device Registration' : 'Enable Push Notifications',
                              icon: Icons.phonelink_ring_rounded,
                              variant: ButtonVariant.primary,
                              isLoading: _registeringPush,
                              onPressed: _registeringPush ? null : _enablePushNotifications,
                            ),
                            AppButton(
                              text: 'Preferences & History',
                              icon: Icons.tune_rounded,
                              variant: ButtonVariant.secondary,
                              onPressed: () => context.go('/member/notifications'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 700 ? 3 : 1;
                      final w = (constraints.maxWidth - (cols - 1) * 14) / cols;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          SizedBox(
                            width: w,
                            child: InkWell(
                              onTap: () => context.go('/member/membership'),
                              child: MetricStatCard(
                                title: 'Current Membership',
                                value: '$daysLeft days',
                                subtitle: activePlan,
                                icon: Icons.card_membership_outlined,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: w,
                            child: InkWell(
                              onTap: () => context.go('/member/workouts'),
                              child: MetricStatCard(
                                title: 'Assigned Workouts',
                                value: '$activeWorkouts',
                                subtitle: 'Coach: ${data['trainerName'] ?? "Assigned"}',
                                icon: Icons.fitness_center_rounded,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: w,
                            child: InkWell(
                              onTap: () => context.go('/member/notifications'),
                              child: MetricStatCard(
                                title: 'Unread Alerts',
                                value: '$unreadCount',
                                subtitle: 'Tap to inspect & navigate',
                                icon: Icons.notifications_active_outlined,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
