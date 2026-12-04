import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/status_badge.dart';
import 'providers/notification_provider.dart';

class NotificationAutomationTab extends ConsumerWidget {
  const NotificationAutomationTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(notificationAutomationRulesProvider);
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
                      'Automated Gym Push Workflows',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tenant-isolated schedules respecting configured gym timezones and idempotent deduplication.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                    ),
                  ],
                ),
              ),
              AppButton(
                text: 'Add Rule',
                icon: Icons.add_rounded,
                variant: ButtonVariant.primary,
                onPressed: () => _openCreateRuleDialog(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: rulesAsync.buildStateWidget(
              context,
              onRetry: () => ref.invalidate(notificationAutomationRulesProvider),
              onData: (rules) => ListView.separated(
                itemCount: rules.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final r = rules[idx];
                  return Container(
                    padding: const EdgeInsets.all(16),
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
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(r.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                  ),
                                  StatusBadge(status: r.isEnabled ? 'Active' : 'Paused'),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Workflow: ${r.workflowType} • Schedule: ${r.scheduleExpression} (${r.timeZoneId}) • Template: ${r.templateCode ?? "Default"}',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Executions: ${r.totalExecutions} • Accepted: ${r.acceptedDispatches} • Failed: ${r.failedDispatches}',
                                style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Switch.adaptive(
                          value: r.isEnabled,
                          onChanged: (v) async {
                            try {
                              await ref.read(notificationActionProvider).toggleAutomationRule(r.id, v);
                              ref.read(feedbackManagerProvider(ref)).showSuccess('${r.name} ${v ? "enabled" : "paused"}.');
                            } catch (e) {
                              ref.read(feedbackManagerProvider(ref)).showError('Failed to toggle rule: $e');
                            }
                          },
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

  void _openCreateRuleDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final scheduleCtrl = TextEditingController(text: '06:00');
    final tzCtrl = TextEditingController(text: 'Asia/Kolkata');
    String workflow = 'DailyWorkoutReminder';
    const workflows = [
      'DailyWorkoutReminder',
      'WorkoutSessionReminder',
      'MembershipExpiry',
      'PaymentConfirmation',
      'NewMemberWelcome',
      'InactivityAlert',
      'WeeklyFitnessSummary',
      'TrainerAssignment',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: AppColors.card(Theme.of(ctx).brightness == Brightness.dark),
          title: const Text('Create Automation Rule'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Rule Name')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: workflow,
                  decoration: const InputDecoration(labelText: 'Workflow Trigger'),
                  items: workflows.map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => workflow = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: scheduleCtrl, decoration: const InputDecoration(labelText: 'Schedule / Offset', hintText: '06:00 or days:7,3,0')),
                const SizedBox(height: 10),
                TextField(controller: tzCtrl, decoration: const InputDecoration(labelText: 'Gym Timezone ID', hintText: 'Asia/Kolkata')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            AppButton(
              text: 'Save Rule',
              variant: ButtonVariant.primary,
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await ref.read(notificationActionProvider).createAutomationRule(
                      name: nameCtrl.text.trim(),
                      workflowType: workflow,
                      scheduleExpression: scheduleCtrl.text.trim(),
                      timeZoneId: tzCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
                ref.read(feedbackManagerProvider(ref)).showSuccess('Automation rule created.');
              },
            ),
          ],
        ),
      ),
    );
  }
}
