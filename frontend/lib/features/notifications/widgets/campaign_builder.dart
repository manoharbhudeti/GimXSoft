import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/states/feedback/app_feedback_manager.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../models/notification_model.dart';
import '../providers/notification_provider.dart';
import 'notification_preview.dart';

class CampaignBuilderDialog extends ConsumerStatefulWidget {
  const CampaignBuilderDialog({super.key});

  @override
  ConsumerState<CampaignBuilderDialog> createState() => _CampaignBuilderDialogState();
}

class _CampaignBuilderDialogState extends ConsumerState<CampaignBuilderDialog> {
  static const List<(String value, String label)> kSegments = [
    ('AllActiveMembers', 'All Active Members'),
    ('ExpiringIn7Days', 'Expiring in 7 Days'),
    ('ExpiringIn3Days', 'Expiring in 3 Days'),
    ('ExpiredMemberships', 'Expired Memberships'),
    ('NewMembersLast14Days', 'New Members (Last 14 Days)'),
    ('PendingPaymentDues', 'Pending Payment Dues'),
    ('WithoutAttendance5Days', 'Inactive 5+ Days'),
    ('WithoutAttendance7Days', 'Inactive 7+ Days'),
    ('WithAssignedWorkouts', 'Members With Assigned Workouts'),
    ('Custom', 'Custom Segment'),
  ];

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _titleCtrl = TextEditingController(text: 'Important Update from {{GymName}}');
  final _bodyCtrl = TextEditingController(text: 'Hi {{MemberName}}, tap to view your updated schedule & offers.');
  final _deepLinkCtrl = TextEditingController(text: '/member/notifications');

  String _segment = 'AllActiveMembers';
  String? _templateId;
  String? _templateCode;
  bool _scheduleLater = false;
  DateTime _scheduledUtc = DateTime.now().toUtc().add(const Duration(hours: 2));
  bool _submitting = false;
  NotificationAudiencePreviewModel? _preview;

  @override
  void initState() {
    super.initState();
    _loadAudiencePreview();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _deepLinkCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAudiencePreview() async {
    try {
      final p = await ref.read(notificationActionProvider).previewAudience(_segment);
      if (mounted) setState(() => _preview = p);
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty || _titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      ref.read(feedbackManagerProvider(ref)).showWarning('Campaign name, title, and body are required.');
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(notificationActionProvider).createCampaign(
            name: _nameCtrl.text.trim(),
            description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
            audienceSegment: _segment,
            templateId: _templateId,
            templateCode: _templateCode,
            title: _titleCtrl.text.trim(),
            body: _bodyCtrl.text.trim(),
            deepLink: _deepLinkCtrl.text.trim().isEmpty ? null : _deepLinkCtrl.text.trim(),
            scheduledAtUtc: _scheduleLater ? _scheduledUtc : null,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
        ref.read(feedbackManagerProvider(ref)).showSuccess(_scheduleLater ? 'Campaign scheduled cleanly.' : 'Broadcast campaign dispatched to FCM.');
      }
    } catch (e) {
      ref.read(feedbackManagerProvider(ref)).showError('Campaign creation failed: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final templates = ref.watch(notificationTemplatesProvider).asData?.value ?? const <NotificationTemplateModel>[];

    return AlertDialog(
      backgroundColor: AppColors.card(isDark),
      title: const Text('Create FCM Broadcast Campaign'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Campaign Name', hintText: 'e.g. Weekend Challenge Push'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _segment,
                decoration: const InputDecoration(labelText: 'Audience Segment'),
                items: kSegments.map((s) => DropdownMenuItem(value: s.$1, child: Text(s.$2))).toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _segment = v);
                  _loadAudiencePreview();
                },
              ),
              if (_preview != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.raised(isDark),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border(isDark)),
                  ),
                  child: Text(
                    'Matched Members: ${_preview!.matchedMembersCount} • Eligible FCM Devices: ${_preview!.eligibleDevicesCount} • Excluded (Opted Out / No Device): ${_preview!.excludedOptOutOrNoDeviceCount}',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary(isDark)),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (templates.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  value: _templateId,
                  decoration: const InputDecoration(labelText: 'Apply Template (Optional)'),
                  items: templates.map((t) => DropdownMenuItem(value: t.id, child: Text(t.templateName))).toList(),
                  onChanged: (id) {
                    final tpl = templates.firstWhere((t) => t.id == id);
                    setState(() {
                      _templateId = tpl.id;
                      _templateCode = tpl.templateCode;
                      _titleCtrl.text = tpl.notificationTitle;
                      _bodyCtrl.text = tpl.notificationBody;
                      _deepLinkCtrl.text = tpl.deepLink ?? '/member/notifications';
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _titleCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Push Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bodyCtrl,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Push Body'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _deepLinkCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Deep Link Route', hintText: '/member/notifications'),
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Schedule for later'),
                subtitle: _scheduleLater ? Text('Scheduled UTC: ${_scheduledUtc.toIso8601String()}') : const Text('Dispatch immediately on submit'),
                value: _scheduleLater,
                onChanged: (v) => setState(() => _scheduleLater = v),
              ),
              const SizedBox(height: 10),
              NotificationPreviewWidget(
                title: _titleCtrl.text,
                body: _bodyCtrl.text,
                deepLink: _deepLinkCtrl.text.trim(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        AppButton(
          text: _scheduleLater ? 'Schedule Campaign' : 'Dispatch Campaign',
          variant: ButtonVariant.primary,
          isLoading: _submitting,
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}
