import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/states/feedback/app_feedback_manager.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/status_badge.dart';
import 'models/notification_model.dart';
import 'notification_automation_tab.dart';
import 'notification_campaigns_tab.dart';
import 'notification_dashboard_tab.dart';
import 'notification_devices_tab.dart';
import 'notification_history_tab.dart';
import 'notification_individual_tab.dart';
import 'notification_templates_tab.dart';
import 'providers/notification_provider.dart';

/// GIMXSOFT CRM — Notification & Engagement Hub
/// Replaces the legacy WhatsApp Hub with Firebase Cloud Messaging push analytics,
/// individual notifications, broadcast campaigns, templates, automations, and device registry.
class NotificationsView extends ConsumerStatefulWidget {
  final String? initialMemberId;
  const NotificationsView({super.key, this.initialMemberId});

  @override
  ConsumerState<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends ConsumerState<NotificationsView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 7,
      vsync: this,
      initialIndex: widget.initialMemberId != null ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openFirebaseSettingsDialog(FirebaseIntegrationModel? integration) {
    final projectCtrl = TextEditingController(text: integration?.projectId ?? '');
    final vapidCtrl = TextEditingController(text: integration?.webVapidKey ?? '');
    final apiKeyCtrl = TextEditingController(text: integration?.apiKey ?? '');
    final appIdCtrl = TextEditingController(text: integration?.appId ?? '');
    final senderCtrl = TextEditingController(text: integration?.messagingSenderId ?? '');
    final tzCtrl = TextEditingController(text: integration?.defaultTimeZoneId ?? 'Asia/Kolkata');
    bool androidOk = integration?.androidConfigured ?? false;
    bool iosOk = integration?.iosConfigured ?? false;
    bool webOk = integration?.webPushConfigured ?? false;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: AppColors.card(Theme.of(ctx).brightness == Brightness.dark),
          title: const Text('Firebase Cloud Messaging Configuration'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Configure public Firebase client settings here. Service account JSON credentials must remain server-side in backend env (Firebase:ServiceAccountCredentials).',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted(Theme.of(ctx).brightness == Brightness.dark)),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: projectCtrl, decoration: const InputDecoration(labelText: 'Firebase Project ID')),
                  const SizedBox(height: 10),
                  TextField(controller: vapidCtrl, decoration: const InputDecoration(labelText: 'Web Push VAPID Public Key')),
                  const SizedBox(height: 10),
                  TextField(controller: apiKeyCtrl, decoration: const InputDecoration(labelText: 'Web Client API Key')),
                  const SizedBox(height: 10),
                  TextField(controller: appIdCtrl, decoration: const InputDecoration(labelText: 'Web App ID')),
                  const SizedBox(height: 10),
                  TextField(controller: senderCtrl, decoration: const InputDecoration(labelText: 'Messaging Sender ID')),
                  const SizedBox(height: 10),
                  TextField(controller: tzCtrl, decoration: const InputDecoration(labelText: 'Default Gym Timezone ID')),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Android FCM (google-services.json) ready'),
                    value: androidOk,
                    onChanged: (v) => setDlg(() => androidOk = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('iOS APNs + GoogleService-Info.plist ready'),
                    value: iosOk,
                    onChanged: (v) => setDlg(() => iosOk = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Web Push Service Worker ready'),
                    value: webOk,
                    onChanged: (v) => setDlg(() => webOk = v ?? false),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
            AppButton(
              text: 'Save Firebase Config',
              variant: ButtonVariant.primary,
              isLoading: saving,
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      try {
                        await ref.read(notificationActionProvider).updateFirebaseIntegration({
                          'projectId': projectCtrl.text.trim(),
                          'webVapidKey': vapidCtrl.text.trim(),
                          'webApiKey': apiKeyCtrl.text.trim(),
                          'webAppId': appIdCtrl.text.trim(),
                          'messagingSenderId': senderCtrl.text.trim(),
                          'defaultTimeZoneId': tzCtrl.text.trim(),
                          'androidConfigured': androidOk,
                          'iosConfigured': iosOk,
                          'webPushConfigured': webOk,
                        });
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        ref.read(feedbackManagerProvider(ref)).showSuccess('Firebase configuration updated.');
                      } catch (e) {
                        setDlg(() => saving = false);
                        ref.read(feedbackManagerProvider(ref)).showError('Update failed: $e');
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(firebaseIntegrationProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final integration = configAsync.asData?.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hub Header
        Container(
          padding: const EdgeInsets.fromLTRB(DesignTokens.space24, DesignTokens.space20, DesignTokens.space24, 0),
          decoration: BoxDecoration(
            color: AppColors.surface(isDark),
            border: Border(bottom: BorderSide(color: AppColors.border(isDark))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 840;
                  final titleBlock = Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                        ),
                        child: Icon(Icons.notifications_active_rounded, color: primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GIMXSOFT CRM — Notification & Engagement Hub',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                            ),
                            Text(
                              'Firebase Cloud Messaging (FCM) push delivery across Android, iOS & Web member apps'
                              '${integration != null && integration.legacyWhatsAppMessagesArchived > 0 ? " • ${integration.legacyWhatsAppMessagesArchived} historical WhatsApp records preserved" : ""}',
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted(isDark)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final actionRow = Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (integration != null)
                        StatusBadge(
                          status: integration.backendCredentialsConfigured
                              ? 'FCM READY'
                              : 'AWAITING FIREBASE CREDENTIALS',
                        ),
                      AppButton(
                        text: 'Firebase Settings',
                        icon: Icons.tune_rounded,
                        size: ButtonSize.sm,
                        variant: ButtonVariant.secondary,
                        onPressed: () => _openFirebaseSettingsDialog(integration),
                      ),
                    ],
                  );

                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleBlock,
                        const SizedBox(height: 12),
                        actionRow,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: titleBlock),
                      const SizedBox(width: 12),
                      actionRow,
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              TabBar(
                controller: _tabController,
                isScrollable: true,
                indicatorColor: primary,
                labelColor: AppColors.textPrimary(isDark),
                unselectedLabelColor: AppColors.textMuted(isDark),
                tabs: const [
                  Tab(icon: Icon(Icons.analytics_outlined, size: 16), text: 'Overview'),
                  Tab(icon: Icon(Icons.send_rounded, size: 16), text: 'Individual Push'),
                  Tab(icon: Icon(Icons.campaign_outlined, size: 16), text: 'Campaigns'),
                  Tab(icon: Icon(Icons.description_outlined, size: 16), text: 'Templates'),
                  Tab(icon: Icon(Icons.auto_awesome_outlined, size: 16), text: 'Automation Rules'),
                  Tab(icon: Icon(Icons.devices_rounded, size: 16), text: 'Devices'),
                  Tab(icon: Icon(Icons.history_rounded, size: 16), text: 'History'),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              const NotificationDashboardTab(),
              NotificationIndividualTab(initialMemberId: widget.initialMemberId),
              const NotificationCampaignsTab(),
              const NotificationTemplatesTab(),
              const NotificationAutomationTab(),
              const NotificationDevicesTab(),
              const NotificationHistoryTab(),
            ],
          ),
        ),
      ],
    );
  }
}
