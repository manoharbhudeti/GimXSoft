import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/skeleton_loader.dart';
import '../../core/widgets/status_badge.dart';
import 'audit_logs_models.dart';
import 'audit_logs_provider.dart';

class AuditLogsView extends ConsumerWidget {
  const AuditLogsView({super.key});

  void _showCreateLogDialog(BuildContext context, WidgetRef ref) {
    final actionCtrl = TextEditingController(text: 'ManualAdjustment');
    final entityCtrl = TextEditingController(text: 'Member');
    final idCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: GlassCard(
              padding: const EdgeInsets.all(DesignTokens.space24),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Record Administrative Audit Log',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: DesignTokens.space16),
                    AppTextField(
                      label: 'Action Name *',
                      hint: 'e.g. RateOverride, DisciplinaryWarning',
                      controller: actionCtrl,
                      validator: (v) => v?.isEmpty == true ? 'Required' : null,
                    ),
                    const SizedBox(height: DesignTokens.space12),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Entity Type *',
                            hint: 'Member, Payment, Branch',
                            controller: entityCtrl,
                            validator: (v) => v?.isEmpty == true ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: DesignTokens.space12),
                        Expanded(
                          child: AppTextField(
                            label: 'Entity Reference ID',
                            hint: 'ID or Code',
                            controller: idCtrl,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: DesignTokens.space12),
                    AppTextField(
                      label: 'Audit Explanation & Notes *',
                      hint: 'Justification for managerial override or system event',
                      controller: detailsCtrl,
                      maxLines: 3,
                      validator: (v) => v?.isEmpty == true ? 'Required' : null,
                    ),
                    const SizedBox(height: DesignTokens.space20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AppButton(text: 'Cancel', variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
                        const SizedBox(width: DesignTokens.space12),
                        AppButton(
                          text: 'Log Entry',
                          variant: ButtonVariant.primary,
                          onPressed: () async {
                            if (formKey.currentState?.validate() ?? false) {
                              Navigator.of(ctx).pop();
                              final ok = await ref.read(auditLogsActionsProvider).createManualLog(
                                actionCtrl.text.trim(),
                                entityCtrl.text.trim(),
                                idCtrl.text.trim(),
                                detailsCtrl.text.trim(),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok ? 'Audit event recorded in permanent log.' : 'Failed to record log.'),
                                    backgroundColor: ok ? AppColors.success : AppColors.error,
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logsAsync = ref.watch(auditLogsListProvider);
    final actionFilter = ref.watch(auditLogActionFilterProvider);
    final entityFilter = ref.watch(auditLogEntityFilterProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'System Security & Operational Audit Logs',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Immutable audit trail recording financial dispatches, access events, and administrative overrides',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary(isDark)),
                    ),
                  ],
                ),
                Row(
                  children: [
                    AppButton(
                      text: 'Export CSV',
                      icon: Icons.file_download_outlined,
                      variant: ButtonVariant.ghost,
                      onPressed: () async {
                        final csv = await ref.read(auditLogsActionsProvider).exportCsv();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(csv != null ? 'Audit logs exported (${csv.split('\n').length} rows).' : 'Export failed.'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(width: DesignTokens.space12),
                    AppButton(
                      text: 'Record Manual Log',
                      icon: Icons.note_add_rounded,
                      variant: ButtonVariant.primary,
                      onPressed: () => _showCreateLogDialog(context, ref),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space24),

            // Filter Bar
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space16, vertical: DesignTokens.space12),
              child: Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      hint: 'Filter by entity type (Member, Payment, Branch)...',
                      prefixIcon: Icons.filter_alt_rounded,
                      onChanged: (v) => ref.read(auditLogEntityFilterProvider.notifier).set(v.isEmpty ? null : v),
                    ),
                  ),
                  const SizedBox(width: DesignTokens.space16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                      borderRadius: DesignTokens.borderSm,
                      border: Border.all(color: AppColors.border(isDark)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: actionFilter ?? 'All',
                        dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                        items: ['All', 'Create', 'Update', 'Delete', 'ManualAdjustment', 'CheckIn', 'Payment']
                            .map((a) => DropdownMenuItem(value: a, child: Text('Action: $a')))
                            .toList(),
                        onChanged: (v) => ref.read(auditLogActionFilterProvider.notifier).set(v),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DesignTokens.space16),

            // Audit Table
            logsAsync.when(
              loading: () => SkeletonLoader(width: double.infinity, height: 320),
              error: (err, _) => Center(child: Text('Error loading audit trail: $err')),
              data: (logs) {
                if (logs.isEmpty) {
                  return GlassCard(
                    padding: const EdgeInsets.all(DesignTokens.space32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.shield_outlined, size: 48, color: AppColors.textMuted(isDark)),
                          const SizedBox(height: 12),
                          Text('No audit records match the selected criteria.', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary(isDark))),
                        ],
                      ),
                    ),
                  );
                }

                return GlassCard(
                  padding: EdgeInsets.zero,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width - 300),
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          isDark ? const Color(0xFF162032) : const Color(0xFFF8FAFC),
                        ),
                        horizontalMargin: DesignTokens.space20,
                        columnSpacing: DesignTokens.space24,
                        columns: const [
                          DataColumn(label: Text('TIMESTAMP (UTC)')),
                          DataColumn(label: Text('ACTION')),
                          DataColumn(label: Text('ENTITY')),
                          DataColumn(label: Text('TARGET ID')),
                          DataColumn(label: Text('DETAILS')),
                        ],
                        rows: logs.map((l) {
                          return DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  DateFormat('yyyy-MM-dd HH:mm:ss').format(l.timestamp),
                                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                                ),
                              ),
                              DataCell(StatusBadge(status: l.action)),
                              DataCell(Text(l.entityName, style: const TextStyle(fontWeight: FontWeight.w600))),
                              DataCell(
                                Text(
                                  l.entityId.length > 12 ? '${l.entityId.substring(0, 12)}...' : l.entityId,
                                  style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark), fontFamily: 'monospace'),
                                ),
                              ),
                              DataCell(
                                Tooltip(
                                  message: l.details,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 360),
                                    child: Text(
                                      l.details,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, color: AppColors.textPrimary(isDark)),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
