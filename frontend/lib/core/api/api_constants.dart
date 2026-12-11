import 'package:flutter/foundation.dart';

class ApiConstants {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) {
      final uri = Uri.base;
      final host = uri.host.toLowerCase();
      if (host == 'localhost' || host == '127.0.0.1' || host == '0.0.0.0') {
        if (uri.port == 3000 || uri.port == 8080 || uri.port == 80 || uri.port == 443) {
          return '${uri.origin}/api';
        }
        return '${uri.scheme}://$host:5128/api';
      }
    }
    return 'https://api.gymxsoft.online/api';
  }

  // Auth & Subscription Trial
  static const String login = '/auth/login';
  static const String registerTenant = '/auth/register-tenant';
  static const String registerTrial = '/auth/register-trial';
  static const String activateMemberPortal = '/auth/activate-member-portal';
  static const String trialStatus = '/auth/trial-status';
  static const String cancelSubscription = '/auth/cancel-subscription';
  static const String refreshToken = '/auth/refresh-token';
  static const String me = '/auth/me';
  static const String changePassword = '/auth/change-password';

  // Leads & Inquiries
  static const String leads = '/leads';
  static const String publicInquiry = '/leads/public-inquiry';

  // Dashboard
  static const String dashboardMetrics = '/dashboard/metrics';

  // Members
  static const String members = '/members';
  static const String exportMembers = '/members/export';

  // Memberships
  static const String membershipPlans = '/memberships/plans';
  static const String subscriptions = '/memberships/subscriptions';
  static const String subscribe = '/memberships/subscribe';

  // Firebase Cloud Messaging & Notification Hub API
  static const String notificationClientConfig = '/notifications/client-config';
  static const String notificationConfig = '/notifications/config';
  static const String notificationDevices = '/notifications/devices';
  static const String notificationDevicesRegister = '/notifications/devices/register';
  static const String notificationDevicesToken = '/notifications/devices/token';
  static const String notificationsSend = '/notifications/send';
  static const String notificationsTest = '/notifications/test';
  static const String notificationsHistory = '/notifications/history';
  static const String notificationsBase = '/notifications';
  static const String notificationTemplates = '/notifications/templates';
  static const String notificationCampaigns = '/notifications/campaigns';
  static const String notificationPreviewAudience = '/notifications/campaigns/preview-audience';
  static const String notificationAutomationRules = '/notifications/automation-rules';
  static const String notificationPreferences = '/notifications/preferences';
  static const String notificationConsent = '/notifications/consent';
  static const String notificationAnalyticsOverview = '/notifications/analytics/overview';
  static const String notificationAnalyticsTrends = '/notifications/analytics/daily-trends';
  static const String notificationAnalyticsFailures = '/notifications/analytics/failures';
  static const String notificationShareWorkout = '/notifications/gym/share-workout';
  static const String notificationSendBmi = '/notifications/gym/send-bmi-report';
  static const String notificationSendExpiry = '/notifications/gym/send-expiry-reminder';
  static const String notificationShareCatalog = '/notifications/gym/share-catalog';

  // Member Companion Portal API
  static const String memberPortalOverview = '/member-portal/overview';
  static const String memberPortalWorkouts = '/member-portal/workouts';
  static const String memberPortalMembership = '/member-portal/membership';
  static const String memberPortalPayments = '/member-portal/payments';
  static const String memberPortalProgress = '/member-portal/progress';

  // Exercises & Workout Catalogue
  static const String exercises = '/exercises';
  static const String exerciseCategories = '/exercises/categories';
  static const String workoutTemplates = '/workouts/templates';
  static const String workoutSchedules = '/workouts/schedules';
  static const String assignWorkoutSchedule = '/workouts/schedules/assign';

  // Member Fitness & Measurement Tracking
  static const String measurements = '/measurements';
  static const String memberMeasurements = '/measurements/member';
  static const String progressCard = '/measurements/progress-card';
  static const String measurementBaseline = '/measurements/baseline';
  static const String onboardingJourney = '/measurements/onboarding';
  static const String onboardingStage = '/measurements/onboarding/stage';

  // Attendance
  static const String attendanceToday = '/attendance/today-summary';
  static const String attendanceHistory = '/attendance/history';
  static const String attendanceCheckIn = '/attendance/check-in';
  static const String attendanceCheckOut = '/attendance/check-out';
  static const String liveOccupancy = '/attendance/live-occupancy';
  static const String simulateScan = '/attendance/simulate-scan';

  // Payments & Billing
  static const String payments = '/payments';
  static const String collectPayment = '/payments/collect';
  static const String posCharge = '/payments/pos-charge';
  static const String financialSummary = '/payments/financial-summary';

  // Trainers & Workouts
  static const String trainers = '/trainers';
  static const String trainerSessions = '/trainers/sessions';
  static const String workouts = '/workouts';

  // Staff & Branches
  static const String staff = '/staff';
  static const String branches = '/branches';

  // Reports & Analytics
  static const String reportRevenue = '/reports/revenue-summary';
  static const String reportAttendance = '/reports/attendance-distribution';
  static const String reportRetention = '/reports/retention-metrics';
  static const String roiCalculator = '/reports/roi-calculator';
  static const String facilityTraffic = '/reports/facility-traffic';
  static const String membershipBreakdown = '/reports/membership-breakdown';

  // Audit Logs
  static const String auditLogs = '/auditlogs';
  static const String auditLogsExport = '/auditlogs/export';

  // Super Admin Control Plane
  static const String superAdminOverview = '/super-admin/overview';
  static const String superAdminTenants = '/super-admin/tenants';
  static const String superAdminInvoices = '/super-admin/invoices';
  static const String superAdminExportCsv = '/super-admin/export-csv';
}

