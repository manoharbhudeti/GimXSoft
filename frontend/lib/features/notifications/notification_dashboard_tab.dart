import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/metric_card.dart';
import '../../core/widgets/status_badge.dart';
import 'providers/notification_provider.dart';

class NotificationDashboardTab extends ConsumerStatefulWidget {
  const NotificationDashboardTab({super.key});

  @override
  ConsumerState<NotificationDashboardTab> createState() => _NotificationDashboardTabState();
}

class _NotificationDashboardTabState extends ConsumerState<NotificationDashboardTab> {
  int _selectedDays = 7;

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(notificationAnalyticsOverviewProvider);
    final trendsAsync = ref.watch(notificationDailyTrendsProvider(_selectedDays));
    final failuresAsync = ref.watch(notificationFailuresProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Honest telemetry notice: distinguish FCM Accepted vs device read receipts
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              border: Border.all(color: primary.withOpacity(0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'FCM Telemetry Note: Counts reflect requests accepted by Firebase Cloud Messaging (AcceptedByFCM), failures, and invalid token cleanups. FCM does not provide external OS-level read receipts.',
                    style: TextStyle(fontSize: 12, color: AppColors.textPrimary(isDark)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesignTokens.space20),

          overviewAsync.buildStateWidget(
            context,
            onRetry: () => ref.invalidate(notificationAnalyticsOverviewProvider),
            onData: (overview) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1000 ? 4 : (constraints.maxWidth >= 600 ? 2 : 1);
                    final cardWidth = (constraints.maxWidth - (cols - 1) * 16) / cols;
                    final cards = [
                      MetricStatCard(
                        title: 'Total Notifications Sent',
                        value: '${overview.totalNotificationsSent}',
                        subtitle: '${overview.fcmAcceptanceRatePercentage}% FCM accepted rate',
                        icon: Icons.notifications_active_outlined,
                      ),
                      MetricStatCard(
                        title: 'Successful FCM Requests',
                        value: '${overview.acceptedByFcmCount}',
                        subtitle: '${overview.queuedCount} queued • ${overview.retryScheduledCount} retrying',
                        icon: Icons.cloud_done_outlined,
                      ),
                      MetricStatCard(
                        title: 'Failed / Invalid Tokens',
                        value: '${overview.failedCount + overview.invalidTokenCount}',
                        subtitle: '${overview.failedCount} failed • ${overview.invalidTokenCount} invalid tokens',
                        icon: Icons.error_outline_rounded,
                      ),
                      MetricStatCard(
                        title: 'Active Registered Devices',
                        value: '${overview.activeRegisteredDevices}',
                        subtitle: 'Android ${overview.androidDevices} • iOS ${overview.iosDevices} • Web ${overview.webDevices}',
                        icon: Icons.devices_other_rounded,
                      ),
                      MetricStatCard(
                        title: 'Active Campaigns',
                        value: '${overview.activeCampaigns}',
                        subtitle: '${overview.scheduledNotifications} scheduled pushes',
                        icon: Icons.campaign_outlined,
                      ),
                      MetricStatCard(
                        title: 'Disabled Preferences',
                        value: '${overview.disabledPreferencesCount}',
                        subtitle: 'Members with push turned off',
                        icon: Icons.notifications_off_outlined,
                      ),
                    ];

                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: cards.map((c) => SizedBox(width: cardWidth, child: c)).toList(),
                    );
                  },
                ),
                const SizedBox(height: DesignTokens.space24),

                // Daily Volume Chart & Category Breakdown
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 900;
                    final chartCard = _buildTrendsCard(context, trendsAsync, isDark, primary);
                    final categoryCard = _buildCategoryBreakdownCard(context, overview.categoryBreakdown, isDark, primary);
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: chartCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: categoryCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        chartCard,
                        const SizedBox(height: 16),
                        categoryCard,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: DesignTokens.space24),

          // Failure Diagnostics Table
          Container(
            padding: const EdgeInsets.all(DesignTokens.space20),
            decoration: BoxDecoration(
              color: AppColors.card(isDark),
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Failure & Invalid Token Diagnostics',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unregistered or expired FCM device tokens are automatically deactivated after dispatch failures.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                ),
                const SizedBox(height: 14),
                failuresAsync.buildStateWidget(
                  context,
                  isEmpty: (list) => list.isEmpty,
                  emptyWidget: const EmptyStateWidget(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Zero dispatch failures',
                    description: 'All recent FCM requests succeeded or await configuration.',
                  ),
                  onRetry: () => ref.invalidate(notificationFailuresProvider),
                  onData: (failures) => Column(
                    children: failures.take(10).map((f) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.raised(isDark),
                          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                          border: Border.all(color: AppColors.border(isDark)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${f.memberName} • ${f.category}',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    f.failureReason ?? f.errorCode ?? 'Unknown error',
                                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary(isDark)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            StatusBadge(status: f.status),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendsCard(
    BuildContext context,
    AsyncValue trendsAsync,
    bool isDark,
    Color primary,
  ) {
    return Container(
      padding: const EdgeInsets.all(DesignTokens.space20),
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
                child: Text(
                  'Daily Push Volume (FCM)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                ),
              ),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 7, label: Text('7D')),
                  ButtonSegment(value: 14, label: Text('14D')),
                  ButtonSegment(value: 30, label: Text('30D')),
                ],
                selected: {_selectedDays},
                onSelectionChanged: (v) => setState(() => _selectedDays = v.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: trendsAsync.buildStateWidget(
              context,
              onRetry: () => ref.invalidate(notificationDailyTrendsProvider(_selectedDays)),
              onData: (trends) {
                if (trends.isEmpty) {
                  return Center(child: Text('No daily activity yet.', style: TextStyle(color: AppColors.textMuted(isDark))));
                }
                return BarChart(
                  BarChartData(
                    gridData: FlGridData(show: true, drawVerticalLine: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, meta) {
                            final idx = val.toInt();
                            if (idx < 0 || idx >= trends.length) return const SizedBox.shrink();
                            if (trends.length > 10 && idx % 3 != 0) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(trends[idx].dateLabel, style: TextStyle(fontSize: 10, color: AppColors.textMuted(isDark))),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(trends.length, (idx) {
                      final t = trends[idx];
                      return BarChartGroupData(
                        x: idx,
                        barRods: [
                          BarChartRodData(
                            toY: t.acceptedByFcm.toDouble(),
                            width: 10,
                            borderRadius: BorderRadius.circular(3),
                            color: primary,
                          ),
                          BarChartRodData(
                            toY: (t.failed + t.invalidToken).toDouble(),
                            width: 6,
                            borderRadius: BorderRadius.circular(3),
                            color: AppColors.error,
                          ),
                        ],
                      );
                    }),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(
    BuildContext context,
    Map<String, int> breakdown,
    bool isDark,
    Color primary,
  ) {
    final entries = breakdown.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<int>(0, (acc, e) => acc + e.value);

    return Container(
      padding: const EdgeInsets.all(DesignTokens.space20),
      decoration: BoxDecoration(
        color: AppColors.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: AppColors.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Notification Category Breakdown',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Text('No notifications dispatched yet.', style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)))
          else
            ...entries.take(7).map((e) {
              final ratio = total > 0 ? e.value / total : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark)),
                          ),
                        ),
                        Text('${e.value}', style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark))),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: AppColors.raised(isDark),
                        valueColor: AlwaysStoppedAnimation<Color>(primary),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
