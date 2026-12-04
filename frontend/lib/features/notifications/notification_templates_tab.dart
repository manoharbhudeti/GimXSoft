import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_badge.dart';
import 'models/notification_model.dart';
import 'providers/notification_provider.dart';
import 'widgets/notification_preview.dart';

class NotificationTemplatesTab extends ConsumerStatefulWidget {
  const NotificationTemplatesTab({super.key});

  @override
  ConsumerState<NotificationTemplatesTab> createState() => _NotificationTemplatesTabState();
}

class _NotificationTemplatesTabState extends ConsumerState<NotificationTemplatesTab> {
  static const List<String> kCategories = [
    'ALL',
    'DailyWorkoutPlan',
    'WorkoutReminder',
    'MembershipExpiry',
    'PaymentConfirmation',
    'WelcomeNotification',
    'InactivityReminder',
    'MembershipRenewal',
    'TrainerAssignment',
    'FitnessProgress',
    'CustomNotification',
  ];

  String _selectedCategory = 'ALL';

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(notificationTemplatesProvider);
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
                      'Application-Managed Notification Templates',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Stored in GIMXSOFT database with strict variable validation & XSS protection.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                    ),
                  ],
                ),
              ),
              AppButton(
                text: 'Create Template',
                icon: Icons.add_rounded,
                variant: ButtonVariant.primary,
                onPressed: () => _openTemplateEditor(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: kCategories.map((c) {
                final selected = c == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c, style: const TextStyle(fontSize: 11)),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedCategory = c),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: templatesAsync.buildStateWidget(
              context,
              onRetry: () => ref.invalidate(notificationTemplatesProvider),
              onData: (templates) {
                final filtered = _selectedCategory == 'ALL'
                    ? templates
                    : templates.where((t) => t.category == _selectedCategory).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text('No templates in $_selectedCategory category.', style: TextStyle(color: AppColors.textMuted(isDark))),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 900 ? 2 : 1;
                    final itemWidth = (constraints.maxWidth - (cols - 1) * 16) / cols;
                    return SingleChildScrollView(
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: filtered.map((t) {
                          return SizedBox(
                            width: itemWidth,
                            child: Container(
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
                                            Text(t.templateName, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                            Text('${t.templateCode} • ${t.category}', style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark))),
                                          ],
                                        ),
                                      ),
                                      StatusBadge(status: t.isActive ? 'Active' : 'Inactive'),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(t.notificationTitle, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark))),
                                  const SizedBox(height: 4),
                                  Text(t.notificationBody, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark))),
                                  if (t.variables.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Variables: ${t.variables.map((v) => "{{$v}}").join(', ')}',
                                      style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark)),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      AppButton(
                                        text: 'Edit',
                                        size: ButtonSize.sm,
                                        variant: ButtonVariant.secondary,
                                        onPressed: () => _openTemplateEditor(existing: t),
                                      ),
                                      AppButton(
                                        text: 'Duplicate',
                                        size: ButtonSize.sm,
                                        variant: ButtonVariant.secondary,
                                        onPressed: () async {
                                          await ref.read(notificationActionProvider).duplicateTemplate(t.id);
                                          ref.read(feedbackManagerProvider(ref)).showSuccess('Template duplicated.');
                                        },
                                      ),
                                      AppButton(
                                        text: 'Delete',
                                        size: ButtonSize.sm,
                                        variant: ButtonVariant.ghost,
                                        onPressed: () => ConfirmDialog.show(
                                          context,
                                          title: 'Delete Notification Template',
                                          message: 'Delete "${t.templateName}" (${t.templateCode})?',
                                          isDestructive: true,
                                          confirmText: 'Delete',
                                          onConfirm: () => ref.read(notificationActionProvider).deleteTemplate(t.id),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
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

  void _openTemplateEditor({NotificationTemplateModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.templateName ?? '');
    final codeCtrl = TextEditingController(text: existing?.templateCode ?? '');
    final titleCtrl = TextEditingController(text: existing?.notificationTitle ?? 'Your update is ready, {{MemberName}}');
    final bodyCtrl = TextEditingController(text: existing?.notificationBody ?? 'Hi {{MemberName}}, tap to review details at {{GymName}}.');
    final deepLinkCtrl = TextEditingController(text: existing?.deepLink ?? '/member/workouts');
    String category = existing?.category ?? 'DailyWorkoutPlan';
    bool isActive = existing?.isActive ?? true;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: AppColors.card(isDark),
            title: Text(existing == null ? 'Create Notification Template' : 'Edit Template'),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Template Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(labelText: 'Template Code', hintText: 'daily_workout_plan'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: kCategories
                          .where((c) => c != 'ALL')
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => category = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      onChanged: (_) => setDlgState(() {}),
                      decoration: const InputDecoration(labelText: 'Notification Title'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: bodyCtrl,
                      maxLines: 3,
                      onChanged: (_) => setDlgState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Notification Body',
                        helperText: 'Placeholders: {{MemberName}}, {{GymName}}, {{WorkoutName}}, {{TrainerName}}, {{MembershipPlan}}, {{ExpiryDate}}, {{Amount}}, {{DaysRemaining}}',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: deepLinkCtrl,
                      onChanged: (_) => setDlgState(() {}),
                      decoration: const InputDecoration(labelText: 'Safe Deep Link (/member/...)'),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Template Active'),
                      value: isActive,
                      onChanged: (v) => setDlgState(() => isActive = v),
                    ),
                    const SizedBox(height: 10),
                    NotificationPreviewWidget(
                      title: titleCtrl.text,
                      body: bodyCtrl.text,
                      deepLink: deepLinkCtrl.text.trim(),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              AppButton(
                text: existing == null ? 'Save Template' : 'Update Template',
                variant: ButtonVariant.primary,
                isLoading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        setDlgState(() => saving = true);
                        try {
                          final actions = ref.read(notificationActionProvider);
                          if (existing == null) {
                            await actions.createTemplate(
                              templateName: nameCtrl.text.trim(),
                              templateCode: codeCtrl.text.trim(),
                              category: category,
                              notificationTitle: titleCtrl.text.trim(),
                              notificationBody: bodyCtrl.text.trim(),
                              deepLink: deepLinkCtrl.text.trim().isEmpty ? null : deepLinkCtrl.text.trim(),
                              isActive: isActive,
                            );
                          } else {
                            await actions.updateTemplate(
                              existing.id,
                              templateName: nameCtrl.text.trim(),
                              templateCode: codeCtrl.text.trim(),
                              category: category,
                              notificationTitle: titleCtrl.text.trim(),
                              notificationBody: bodyCtrl.text.trim(),
                              deepLink: deepLinkCtrl.text.trim().isEmpty ? null : deepLinkCtrl.text.trim(),
                              isActive: isActive,
                            );
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          ref.read(feedbackManagerProvider(ref)).showSuccess('Template saved.');
                        } catch (e) {
                          setDlgState(() => saving = false);
                          ref.read(feedbackManagerProvider(ref)).showError('Save failed: $e');
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }
}
