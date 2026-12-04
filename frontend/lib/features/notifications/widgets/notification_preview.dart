import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';

/// Live Android/iOS mobile lock-screen preview of an FCM push notification.
class NotificationPreviewWidget extends StatelessWidget {
  final String title;
  final String body;
  final String? deepLink;
  final String? appName;
  final Map<String, String>? sampleVariables;

  const NotificationPreviewWidget({
    super.key,
    required this.title,
    required this.body,
    this.deepLink,
    this.appName = 'GIMXSOFT',
    this.sampleVariables,
  });

  static String renderPreview(String raw, Map<String, String>? custom) {
    final defaults = <String, String>{
      'MemberName': 'Marcus Vance',
      'GymName': 'Titan Fitness Club',
      'WorkoutName': 'Upper Body Power Split',
      'TrainerName': 'Coach Elena',
      'MembershipPlan': 'Annual Elite',
      'ExpiryDate': '20 Dec 2026',
      'Amount': '₹2,499',
      'DaysRemaining': '5',
      ...?custom,
    };
    var output = raw;
    defaults.forEach((key, val) {
      output = output.replaceAll('{{$key}}', val);
    });
    return output;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final renderedTitle = renderPreview(title.isEmpty ? 'Notification Title' : title, sampleVariables);
    final renderedBody = renderPreview(body.isEmpty ? 'Notification message preview appears here...' : body, sampleVariables);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(color: AppColors.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.smartphone_rounded, size: 14, color: primary),
              const SizedBox(width: 6),
              Text(
                'LIVE MOBILE PUSH PREVIEW',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.card(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Center(
                        child: Text(
                          'G',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF0A0A0A)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$appName • now',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted(isDark)),
                      ),
                    ),
                    Icon(Icons.notifications_active_outlined, size: 14, color: AppColors.textMuted(isDark)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  renderedTitle,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                ),
                const SizedBox(height: 4),
                Text(
                  renderedBody,
                  style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary(isDark)),
                ),
                if (deepLink != null && deepLink!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.raised(isDark),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Tap opens: $deepLink',
                      style: TextStyle(fontSize: 10, color: AppColors.textMuted(isDark)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
