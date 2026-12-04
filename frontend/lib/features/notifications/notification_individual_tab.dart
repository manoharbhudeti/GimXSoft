import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/states/feedback/app_state_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/status_badge.dart';
import '../members/member_models.dart';
import '../members/members_provider.dart';
import 'models/notification_model.dart';
import 'providers/notification_provider.dart';
import 'widgets/notification_preview.dart';

class NotificationIndividualTab extends ConsumerStatefulWidget {
  final String? initialMemberId;
  const NotificationIndividualTab({super.key, this.initialMemberId});

  @override
  ConsumerState<NotificationIndividualTab> createState() => _NotificationIndividualTabState();
}

class _NotificationIndividualTabState extends ConsumerState<NotificationIndividualTab> {
  final _searchCtrl = TextEditingController();
  final _titleCtrl = TextEditingController(text: 'Update from {{GymName}}, {{MemberName}}');
  final _bodyCtrl = TextEditingController(text: 'Tap to check your latest gym update inside GIMXSOFT.');
  final _deepLinkCtrl = TextEditingController(text: '/member/notifications');

  String? _selectedMemberId;
  String? _selectedTemplateId;
  String? _selectedTemplateCode;
  String _selectedCategory = 'CustomNotification';
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _selectedMemberId = widget.initialMemberId;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _deepLinkCtrl.dispose();
    super.dispose();
  }

  void _applyTemplate(NotificationTemplateModel tpl) {
    setState(() {
      _selectedTemplateId = tpl.id;
      _selectedTemplateCode = tpl.templateCode;
      _selectedCategory = tpl.category;
      _titleCtrl.text = tpl.notificationTitle;
      _bodyCtrl.text = tpl.notificationBody;
      _deepLinkCtrl.text = tpl.deepLink ?? '/member/notifications';
    });
  }

  Future<void> _sendPush({bool isTest = false}) async {
    if (_selectedMemberId == null) {
      ref.read(feedbackManagerProvider(ref)).showWarning('Select a gym member first.');
      return;
    }
    if (_titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      ref.read(feedbackManagerProvider(ref)).showWarning('Title and notification message body are required.');
      return;
    }

    setState(() => _isSending = true);
    try {
      final actions = ref.read(notificationActionProvider);
      final result = isTest
          ? await actions.sendTestPush(
              memberId: _selectedMemberId,
              title: _titleCtrl.text.trim(),
              body: _bodyCtrl.text.trim(),
            )
          : await actions.sendIndividual(
              memberId: _selectedMemberId!,
              title: _titleCtrl.text.trim(),
              body: _bodyCtrl.text.trim(),
              category: _selectedCategory,
              templateId: _selectedTemplateId,
              templateCode: _selectedTemplateCode,
              deepLink: _deepLinkCtrl.text.trim().isEmpty ? null : _deepLinkCtrl.text.trim(),
            );

      final accepted = (result['acceptedByFcmCount'] as num?)?.toInt() ?? 0;
      final status = result['status']?.toString() ?? 'Unknown';
      final msg = result['message']?.toString();
      if (accepted > 0) {
        ref.read(feedbackManagerProvider(ref)).showSuccess('Push accepted by FCM for $accepted device(s).');
      } else {
        ref.read(feedbackManagerProvider(ref)).showWarning(msg ?? 'Push recorded with status: $status');
      }
    } catch (e) {
      ref.read(feedbackManagerProvider(ref)).showError('Dispatch failed: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersListProvider);
    final templatesAsync = ref.watch(notificationTemplatesProvider);
    final devicesAsync = ref.watch(notificationDevicesProvider);
    final historyAsync = ref.watch(notificationHistoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final membersPanel = _buildMemberListPanel(context, membersAsync, devicesAsync, isDark, primary);
          final composerPanel = _buildComposerPanel(context, membersAsync, templatesAsync, historyAsync, isDark);

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 310, child: membersPanel),
                const SizedBox(width: 20),
                Expanded(child: composerPanel),
              ],
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: 280, child: membersPanel),
                const SizedBox(height: 16),
                composerPanel,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMemberListPanel(
    BuildContext context,
    AsyncValue<List<MemberModel>> membersAsync,
    AsyncValue<List<MemberDeviceModel>> devicesAsync,
    bool isDark,
    Color primary,
  ) {
    final deviceList = devicesAsync.asData?.value ?? const <MemberDeviceModel>[];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(isDark),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: AppColors.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Select Member', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark))),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Search name, code or email...',
              prefixIcon: Icon(Icons.search_rounded, size: 18),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: membersAsync.buildStateWidget(
              context,
              onRetry: () => ref.invalidate(membersListProvider),
              onData: (members) {
                final q = _searchCtrl.text.trim().toLowerCase();
                final filtered = members.where((m) {
                  if (q.isEmpty) return true;
                  return m.fullName.toLowerCase().contains(q) ||
                      m.memberCode.toLowerCase().contains(q) ||
                      m.email.toLowerCase().contains(q);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(child: Text('No matching members.', style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark))));
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final m = filtered[idx];
                    final activeCount = deviceList.where((d) => d.memberId == m.id && d.isActive).length;
                    final selected = m.id == _selectedMemberId;
                    return InkWell(
                      onTap: () => setState(() => _selectedMemberId = m.id),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: selected ? primary.withOpacity(0.14) : AppColors.raised(isDark),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: selected ? primary : AppColors.border(isDark)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.fullName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark))),
                                  Text('${m.memberCode} • ${m.currentPlanName ?? m.status}', style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark))),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: activeCount > 0 ? AppColors.success.withOpacity(0.15) : AppColors.card(isDark),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '$activeCount dev',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: activeCount > 0 ? AppColors.success : AppColors.textMuted(isDark),
                                ),
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildComposerPanel(
    BuildContext context,
    AsyncValue<List<MemberModel>> membersAsync,
    AsyncValue<List<NotificationTemplateModel>> templatesAsync,
    AsyncValue<List<NotificationMessageModel>> historyAsync,
    bool isDark,
  ) {
    final selectedMember = membersAsync.asData?.value.cast<MemberModel?>().firstWhere(
          (m) => m?.id == _selectedMemberId,
          orElse: () => null,
        );

    final memberHistory = (historyAsync.asData?.value ?? const <NotificationMessageModel>[])
        .where((h) => _selectedMemberId == null || h.memberId == _selectedMemberId)
        .take(6)
        .toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedMember != null ? 'Push to ${selectedMember.fullName}' : 'Individual Push Notification Composer',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedMember != null
                                ? '${selectedMember.email} • Plan: ${selectedMember.currentPlanName ?? "None"}'
                                : 'Choose a member on the left to hydrate {{MemberName}} and target registered FCM devices.',
                            style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                          ),
                        ],
                      ),
                    ),
                    if (selectedMember != null) StatusBadge(status: selectedMember.status),
                  ],
                ),
                const SizedBox(height: 16),

                // Template Picker
                templatesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (templates) => DropdownButtonFormField<String>(
                    value: _selectedTemplateId,
                    decoration: const InputDecoration(
                      labelText: 'Load Reusable Notification Template (Optional)',
                      isDense: true,
                    ),
                    items: templates
                        .where((t) => t.isActive)
                        .map((t) => DropdownMenuItem(value: t.id, child: Text('${t.templateName} (${t.category})')))
                        .toList(),
                    onChanged: (id) {
                      final match = templates.firstWhere((t) => t.id == id);
                      _applyTemplate(match);
                    },
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: _titleCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Notification Title', isDense: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 3,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Notification Body', isDense: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _deepLinkCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Authenticated Deep Link (optional)',
                    hintText: '/member/workouts',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 16),

                NotificationPreviewWidget(
                  title: _titleCtrl.text,
                  body: _bodyCtrl.text,
                  deepLink: _deepLinkCtrl.text.trim(),
                  sampleVariables: selectedMember != null
                      ? {'MemberName': selectedMember.fullName, 'MembershipPlan': selectedMember.currentPlanName ?? 'Active Plan'}
                      : null,
                ),
                const SizedBox(height: 16),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    AppButton(
                      text: 'Send Push Notification',
                      icon: Icons.send_rounded,
                      variant: ButtonVariant.primary,
                      isLoading: _isSending,
                      onPressed: _isSending ? null : () => _sendPush(isTest: false),
                    ),
                    AppButton(
                      text: 'Send Test Push',
                      icon: Icons.science_outlined,
                      variant: ButtonVariant.secondary,
                      isLoading: _isSending,
                      onPressed: _isSending ? null : () => _sendPush(isTest: true),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Recent history for member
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
                  selectedMember != null ? 'Recent Push History — ${selectedMember.fullName}' : 'Recent Push History',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                ),
                const SizedBox(height: 10),
                if (memberHistory.isEmpty)
                  Text('No push notifications recorded yet.', style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)))
                else
                  ...memberHistory.map((h) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(h.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(isDark))),
                        subtitle: Text(
                          '${h.body}${h.failureReason != null ? "\nNote: ${h.failureReason}" : ""}',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary(isDark)),
                        ),
                        trailing: StatusBadge(status: h.status),
                      )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
