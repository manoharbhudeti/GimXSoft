import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/states/feedback/app_state_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_card.dart';
import '../../../core/widgets/status_badge.dart';
import 'providers/member_portal_provider.dart';

class MemberMembershipView extends ConsumerWidget {
  const MemberMembershipView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subAsync = ref.watch(memberPortalMembershipProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My Membership Plans', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
              const SizedBox(height: 14),
              subAsync.buildStateWidget(
                context,
                isEmpty: (list) => list.isEmpty,
                emptyWidget: const EmptyStateWidget(
                  icon: Icons.card_membership_outlined,
                  title: 'No memberships recorded',
                  description: 'Contact the front desk to enroll in a membership plan.',
                ),
                onRetry: () => ref.invalidate(memberPortalMembershipProvider),
                onData: (subs) => Column(
                  children: subs.map((s) {
                    return Card(
                      color: AppColors.card(isDark),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(s['membershipPlanName']?.toString() ?? 'Membership Plan',
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                        subtitle: Text(
                          'Valid: ${s['startDate']?.toString().split('T').first} -> ${s['endDate']?.toString().split('T').first} • Paid: ₹${s['pricePaid']}',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                        ),
                        trailing: StatusBadge(status: s['status']?.toString() ?? 'Active'),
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

class MemberPaymentsView extends ConsumerWidget {
  const MemberPaymentsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(memberPortalPaymentsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My Payment History', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
              const SizedBox(height: 14),
              paymentsAsync.buildStateWidget(
                context,
                isEmpty: (list) => list.isEmpty,
                emptyWidget: const EmptyStateWidget(
                  icon: Icons.receipt_long_outlined,
                  title: 'No payments found',
                  description: 'Your membership & PT fee receipts will appear here.',
                ),
                onRetry: () => ref.invalidate(memberPortalPaymentsProvider),
                onData: (payments) => Column(
                  children: payments.map((p) {
                    return Card(
                      color: AppColors.card(isDark),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text('${p['invoiceNumber']} • ₹${p['amount']}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                        subtitle: Text(
                          '${p['paymentMethod']} • ${p['createdAt']?.toString().split('T').first}',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                        ),
                        trailing: StatusBadge(status: p['status']?.toString() ?? 'Completed'),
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

class MemberProgressView extends ConsumerWidget {
  const MemberProgressView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(memberPortalProgressProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My Fitness Progress', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
              const SizedBox(height: 14),
              progressAsync.buildStateWidget(
                context,
                onRetry: () => ref.invalidate(memberPortalProgressProvider),
                onData: (data) {
                  final measurements = (data['measurements'] as List? ?? const [])
                      .map((e) => Map<String, dynamic>.from(e as Map))
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: MetricStatCard(
                              title: 'Total Check-Ins',
                              value: '${data['attendanceCount'] ?? 0}',
                              subtitle: 'Recorded visits',
                              icon: Icons.qr_code_scanner_rounded,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: MetricStatCard(
                              title: 'Workouts Completed',
                              value: '${data['workoutCompletionsCount'] ?? 0}',
                              subtitle: 'Logged sessions',
                              icon: Icons.check_circle_outline_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (measurements.isEmpty)
                        Text('No body composition measurements logged yet.', style: TextStyle(color: AppColors.textMuted(isDark)))
                      else
                        ...measurements.map((m) => Card(
                              color: AppColors.card(isDark),
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(
                                  'Weight: ${m['weightKg']} kg • BMI: ${m['bmi']}',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                                ),
                                subtitle: Text(
                                  'Body Fat: ${m['bodyFatPercentage'] ?? "-"}% • Date: ${m['recordedAt']?.toString().split('T').first}',
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                                ),
                              ),
                            )),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
