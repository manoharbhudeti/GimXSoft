import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/metric_card.dart';
import '../../core/widgets/skeleton_loader.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/auth_provider.dart';
import '../memberships/memberships_provider.dart';
import 'leads_models.dart';
import 'leads_provider.dart';

class LeadsView extends ConsumerWidget {
  const LeadsView({super.key});

  static const List<String> kStages = [
    'New',
    'Contacted',
    'Interested',
    'TrialScheduled',
    'TrialCompleted',
    'Converted',
    'Lost',
  ];

  static const List<String> kSources = [
    'WalkIn',
    'Website',
    'Phone',
    'Referral',
    'SocialMedia',
    'Advertisement',
    'Other',
  ];

  void _showAddLeadDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final valCtrl = TextEditingController(text: '1500');
    final notesCtrl = TextEditingController();
    String selectedSource = 'WalkIn';
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: GlassCard(
                  padding: const EdgeInsets.all(DesignTokens.space24),
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Capture New Lead',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space16),
                          AppTextField(
                            label: 'Prospect Full Name *',
                            hint: 'e.g. Rahul Sharma',
                            controller: nameCtrl,
                            validator: (v) => v?.isEmpty == true ? 'Required' : null,
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          Row(
                            children: [
                              Expanded(
                                child: AppTextField(
                                  label: 'Phone Number *',
                                  hint: '+91 98765 43210',
                                  controller: phoneCtrl,
                                  validator: (v) => v?.isEmpty == true ? 'Required' : null,
                                ),
                              ),
                              const SizedBox(width: DesignTokens.space12),
                              Expanded(
                                child: AppTextField(
                                  label: 'Email',
                                  hint: 'rahul@example.com',
                                  controller: emailCtrl,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Lead Source', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary(isDark))),
                                    const SizedBox(height: DesignTokens.space6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      decoration: BoxDecoration(
                                        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                                        borderRadius: DesignTokens.borderSm,
                                        border: Border.all(color: AppColors.border(isDark)),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: selectedSource,
                                          isExpanded: true,
                                          dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                                          items: kSources.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                                          onChanged: (v) => setState(() => selectedSource = v!),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: DesignTokens.space12),
                              Expanded(
                                child: AppTextField(
                                  label: 'Est. Deal Value (₹)',
                                  hint: '1500',
                                  controller: valCtrl,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          AppTextField(
                            label: 'Fitness Goals & Notes',
                            hint: 'Looking for weight loss & personal training consultation',
                            controller: notesCtrl,
                            maxLines: 2,
                          ),
                          const SizedBox(height: DesignTokens.space24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              AppButton(
                                text: 'Cancel',
                                variant: ButtonVariant.ghost,
                                onPressed: () => Navigator.of(ctx).pop(),
                              ),
                              const SizedBox(width: DesignTokens.space12),
                              AppButton(
                                text: 'Save Prospect',
                                variant: ButtonVariant.primary,
                                onPressed: () async {
                                  if (formKey.currentState?.validate() ?? false) {
                                    Navigator.of(ctx).pop();
                                    final authState = ref.read(authProvider);
                                    final branchId = authState.selectedBranch?.id ?? (authState.branches.isNotEmpty ? authState.branches.first.id : '');
                                    final ok = await ref.read(leadsActionsProvider).createLead({
                                      'branchId': branchId,
                                      'fullName': nameCtrl.text.trim(),
                                      'phone': phoneCtrl.text.trim(),
                                      'email': emailCtrl.text.trim(),
                                      'source': selectedSource,
                                      'estimatedValue': double.tryParse(valCtrl.text.trim()) ?? 0.0,
                                      'notes': notesCtrl.text.trim(),
                                    });
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(ok ? 'Lead captured successfully!' : 'Failed to save lead.'),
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
              ),
            );
          },
        );
      },
    );
  }

  void _showConvertDialog(BuildContext context, WidgetRef ref, LeadModel lead) {
    final plansAsync = ref.read(membershipPlansProvider);
    String? selectedPlanId;
    final addressCtrl = TextEditingController();
    final emergencyNameCtrl = TextEditingController();
    final emergencyPhoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: GlassCard(
                  padding: const EdgeInsets.all(DesignTokens.space24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.how_to_reg_rounded, color: AppColors.secondary, size: 24),
                          const SizedBox(width: DesignTokens.space10),
                          Text(
                            'Convert Lead to Active Member',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Converting ${lead.fullName} will create an active member profile and assign a barcode ID.',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary(isDark)),
                      ),
                      const SizedBox(height: DesignTokens.space16),
                      Text('Initial Membership Plan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary(isDark))),
                      const SizedBox(height: DesignTokens.space6),
                      plansAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (_, __) => const Text('Error loading plans'),
                        data: (plans) {
                          if (selectedPlanId == null && plans.isNotEmpty) {
                            selectedPlanId = plans.first.id;
                          }
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                              borderRadius: DesignTokens.borderSm,
                              border: Border.all(color: AppColors.border(isDark)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedPlanId,
                                isExpanded: true,
                                dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                                items: plans.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} - ₹${p.price.toStringAsFixed(0)}'))).toList(),
                                onChanged: (v) => setState(() => selectedPlanId = v),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              label: 'Emergency Contact Name',
                              hint: 'Parent / Spouse',
                              controller: emergencyNameCtrl,
                            ),
                          ),
                          const SizedBox(width: DesignTokens.space12),
                          Expanded(
                            child: AppTextField(
                              label: 'Emergency Phone',
                              hint: '+91 90000 00000',
                              controller: emergencyPhoneCtrl,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Residential Address',
                        hint: 'Flat 402, Green Valley Apartments',
                        controller: addressCtrl,
                      ),
                      const SizedBox(height: DesignTokens.space24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AppButton(
                            text: 'Cancel',
                            variant: ButtonVariant.ghost,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                          const SizedBox(width: DesignTokens.space12),
                          AppButton(
                            text: 'Confirm Conversion',
                            variant: ButtonVariant.primary,
                            onPressed: () async {
                              Navigator.of(ctx).pop();
                              final ok = await ref.read(leadsActionsProvider).convertLead(
                                lead.id,
                                initialPlanId: selectedPlanId,
                                emergencyContact: emergencyNameCtrl.text.trim(),
                                emergencyPhone: emergencyPhoneCtrl.text.trim(),
                                address: addressCtrl.text.trim(),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok ? '${lead.fullName} converted to Member successfully!' : 'Conversion failed.'),
                                    backgroundColor: ok ? AppColors.success : AppColors.error,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddActivityDialog(BuildContext context, WidgetRef ref, LeadModel lead) {
    final descCtrl = TextEditingController();
    String activityType = 'Call';

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GlassCard(
                  padding: const EdgeInsets.all(DesignTokens.space24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Log Follow-up Activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                      const SizedBox(height: 8),
                      Text('Record outreach or appointment note for ${lead.fullName}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark))),
                      const SizedBox(height: DesignTokens.space16),
                      Text('Activity Channel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary(isDark))),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                          borderRadius: DesignTokens.borderSm,
                          border: Border.all(color: AppColors.border(isDark)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: activityType,
                            isExpanded: true,
                            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                            items: ['Call', 'WhatsApp', 'FacilityTour', 'TrialSession', 'Email', 'Note'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (v) => setState(() => activityType = v!),
                          ),
                        ),
                      ),
                      const SizedBox(height: DesignTokens.space12),
                      AppTextField(
                        label: 'Discussion Notes *',
                        hint: 'e.g. Discussed 6-month annual package, client attending trial Saturday 10 AM',
                        controller: descCtrl,
                        maxLines: 3,
                      ),
                      const SizedBox(height: DesignTokens.space20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AppButton(text: 'Cancel', variant: ButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
                          const SizedBox(width: DesignTokens.space12),
                          AppButton(
                            text: 'Save Activity',
                            variant: ButtonVariant.primary,
                            onPressed: () async {
                              if (descCtrl.text.trim().isEmpty) return;
                              Navigator.of(ctx).pop();
                              final ok = await ref.read(leadsActionsProvider).addActivity(lead.id, activityType, descCtrl.text.trim());
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok ? 'Activity logged!' : 'Failed to record activity.'),
                                    backgroundColor: ok ? AppColors.success : AppColors.error,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final leadsAsync = ref.watch(leadsListProvider);
    final stageFilter = ref.watch(leadStageFilterProvider);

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
                      'Prospect Pipeline & Leads CRM',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Capture walk-in inquiries, track trial workouts, and convert prospects to gym members',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary(isDark)),
                    ),
                  ],
                ),
                AppButton(
                  text: 'Capture Lead',
                  icon: Icons.person_add_alt_1_rounded,
                  variant: ButtonVariant.primary,
                  onPressed: () => _showAddLeadDialog(context, ref),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space24),

            // Top Funnel Metrics
            leadsAsync.when(
              loading: () => SkeletonLoader(width: double.infinity, height: 110),
              error: (_, __) => const SizedBox.shrink(),
              data: (leads) {
                final newLeads = leads.where((l) => l.stage == 'New').length;
                final trials = leads.where((l) => l.stage.contains('Trial')).length;
                final converted = leads.where((l) => l.stage == 'Converted').length;
                final totalVal = leads.fold<double>(0.0, (acc, l) => acc + l.estimatedValue);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cardWidth = constraints.maxWidth > 1000
                        ? (constraints.maxWidth - (3 * 16)) / 4
                        : (constraints.maxWidth - 16) / 2;

                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: cardWidth,
                          child: MetricStatCard(
                            title: 'Active Inquiries',
                            value: '${leads.length}',
                            subtitle: '$newLeads fresh leads this cycle',
                            icon: Icons.contact_phone_rounded,
                            iconColor: AppColors.primary,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: MetricStatCard(
                            title: 'Trial Sessions',
                            value: '$trials',
                            subtitle: 'Scheduled or completed visits',
                            icon: Icons.fitness_center_rounded,
                            iconColor: AppColors.secondary,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: MetricStatCard(
                            title: 'Member Conversions',
                            value: '$converted',
                            subtitle: 'Successfully onboarded athletes',
                            icon: Icons.check_circle_rounded,
                            iconColor: AppColors.accentCyan,
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          child: MetricStatCard(
                            title: 'Pipeline Potential',
                            value: '₹${NumberFormat.compact().format(totalVal)}',
                            subtitle: 'Estimated annual membership value',
                            icon: Icons.monetization_on_rounded,
                            iconColor: AppColors.warning,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: DesignTokens.space24),

            // Filters & Search Bar
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space16, vertical: DesignTokens.space12),
              child: Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      hint: 'Search prospect name, phone, or email...',
                      prefixIcon: Icons.search_rounded,
                      onChanged: (v) => ref.read(leadSearchQueryProvider.notifier).set(v),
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
                        value: stageFilter ?? 'All',
                        dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                        items: ['All', ...kStages].map((s) => DropdownMenuItem(value: s, child: Text('Stage: $s'))).toList(),
                        onChanged: (v) => ref.read(leadStageFilterProvider.notifier).set(v),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DesignTokens.space16),

            // Leads Table
            leadsAsync.when(
              loading: () => SkeletonLoader(width: double.infinity, height: 340),
              error: (err, _) => Center(child: Text('Error loading leads: $err')),
              data: (leads) {
                if (leads.isEmpty) {
                  return GlassCard(
                    padding: const EdgeInsets.all(DesignTokens.space32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.person_search_rounded, size: 48, color: AppColors.textMuted(isDark)),
                          const SizedBox(height: 12),
                          Text('No leads match the current filters.', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary(isDark))),
                          const SizedBox(height: 4),
                          Text('Click "Capture Lead" to register prospective walk-ins or web inquiries.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark))),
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
                          DataColumn(label: Text('PROSPECT NAME')),
                          DataColumn(label: Text('STAGE')),
                          DataColumn(label: Text('CONTACT')),
                          DataColumn(label: Text('SOURCE')),
                          DataColumn(label: Text('EST. VALUE')),
                          DataColumn(label: Text('CREATED')),
                          DataColumn(label: Text('ACTIONS')),
                        ],
                        rows: leads.map((lead) {
                          return DataRow(
                            cells: [
                              DataCell(
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(lead.fullName, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
                                    if (lead.notes != null && lead.notes!.isNotEmpty)
                                      Text(lead.notes!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark))),
                                  ],
                                ),
                              ),
                              DataCell(
                                PopupMenuButton<String>(
                                  tooltip: 'Change Stage',
                                  child: StatusBadge(status: lead.stage),
                                  itemBuilder: (ctx) => kStages.map((s) => PopupMenuItem(value: s, child: Text('Move to: $s'))).toList(),
                                  onSelected: (newStage) async {
                                    await ref.read(leadsActionsProvider).updateLeadStage(lead.id, newStage);
                                  },
                                ),
                              ),
                              DataCell(
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(lead.phone, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark))),
                                    if (lead.email.isNotEmpty)
                                      Text(lead.email, style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark))),
                                  ],
                                ),
                              ),
                              DataCell(StatusBadge(status: lead.source)),
                              DataCell(Text('₹${lead.estimatedValue.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                              DataCell(Text(DateFormat('dd MMM yyyy').format(lead.createdAt), style: TextStyle(fontSize: 12, color: AppColors.textSecondary(isDark)))),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.add_comment_rounded, size: 18, color: AppColors.primary),
                                      tooltip: 'Log Activity / Note',
                                      splashRadius: 18,
                                      onPressed: () => _showAddActivityDialog(context, ref, lead),
                                    ),
                                    if (lead.stage != 'Converted')
                                      IconButton(
                                        icon: const Icon(Icons.person_add_rounded, size: 18, color: AppColors.secondary),
                                        tooltip: 'Convert to Member',
                                        splashRadius: 18,
                                        onPressed: () => _showConvertDialog(context, ref, lead),
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                                      tooltip: 'Delete Lead',
                                      splashRadius: 18,
                                      onPressed: () {
                                        ConfirmDialog.show(
                                          context,
                                          title: 'Delete Prospect',
                                          message: 'Are you sure you want to remove ${lead.fullName} from the pipeline?',
                                          confirmText: 'Delete',
                                          isDestructive: true,
                                          onConfirm: () async {
                                            await ref.read(leadsActionsProvider).deleteLead(lead.id);
                                          },
                                        );
                                      },
                                    ),
                                  ],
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
