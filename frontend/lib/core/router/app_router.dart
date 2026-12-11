import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/attendance/attendance_terminal_view.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_view.dart';
import '../../features/auth/signup_view.dart';
import '../../features/branches/branches_view.dart';
import '../../features/dashboard/dashboard_view.dart';
import '../../features/landing/landing_view.dart';
import '../../features/measurements/fitness_progress_view.dart';
import '../../features/member_portal/member_home_view.dart';
import '../../features/member_portal/member_membership_payments_progress_views.dart';
import '../../features/member_portal/member_notifications_view.dart';
import '../../features/member_portal/member_shell_view.dart';
import '../../features/member_portal/member_workouts_view.dart';
import '../../features/members/members_view.dart';
import '../../features/memberships/memberships_view.dart';
import '../../features/notifications/notifications_view.dart';
import '../../features/payments/payments_view.dart';
import '../../features/reports/reports_view.dart';
import '../../features/settings/settings_view.dart';
import '../../features/staff/staff_view.dart';
import '../../features/super_admin/super_admin_view.dart';
import '../../features/trainers/trainers_view.dart';
import '../../features/workouts/workout_library_view.dart';
import '../../features/workouts/workout_scheduler_view.dart';
import '../../layout/app_shell.dart';

class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.isAuthenticated != next.isAuthenticated ||
          prev?.isCheckingSession != next.isCheckingSession ||
          prev?.user?.role != next.user?.role) {
        notifyListeners();
      }
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _AuthRouterRefreshNotifier(ref);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    errorBuilder: (context, state) => const LoginView(),
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isAuth = authState.isAuthenticated;
      final isMember = authState.user?.isMember == true;
      final isSuperAdmin = authState.user?.isSuperAdmin == true;
      final loc = state.matchedLocation;
      final isLoggingIn = loc == '/login' || loc == '/signup' || loc == '/register';
      final isLanding = loc == '/' || loc == '/landing';
      final isMemberRoute = loc == '/member' || loc.startsWith('/member/');
      final isSuperAdminRoute = loc == '/super-admin' || loc.startsWith('/super-admin/');

      if (isLanding) {
        return null;
      }
      // Preserve refreshed protected deep links while initial session hydration finishes.
      if (!isAuth && !isLoggingIn && authState.isCheckingSession) {
        return null;
      }
      if (!isAuth && !isLoggingIn) {
        return '/login';
      }
      if (isAuth && isLoggingIn) {
        return isSuperAdmin ? '/super-admin' : (isMember ? '/member' : '/dashboard');
      }
      if (isAuth && isSuperAdmin && !isSuperAdminRoute) {
        return '/super-admin';
      }
      if (isAuth && !isSuperAdmin && isSuperAdminRoute) {
        return isMember ? '/member' : '/dashboard';
      }
      if (isAuth && isMember && !isMemberRoute) {
        return '/member';
      }
      if (isAuth && !isMember && isMemberRoute) {
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const LandingView(),
      ),
      GoRoute(
        path: '/landing',
        builder: (context, state) => const LandingView(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginView(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupView(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const SignupView(),
      ),
      GoRoute(
        path: '/super-admin',
        pageBuilder: (context, state) => const NoTransitionPage(child: SuperAdminView()),
      ),
      ShellRoute(
        builder: (context, state, child) => MemberShellView(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/member',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberHomeView()),
          ),
          GoRoute(
            path: '/member/workouts',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberWorkoutsView()),
          ),
          GoRoute(
            path: '/member/workouts/:id',
            pageBuilder: (context, state) => NoTransitionPage(
              child: MemberWorkoutsView(workoutScheduleId: state.pathParameters['id']),
            ),
          ),
          GoRoute(
            path: '/member/membership',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberMembershipView()),
          ),
          GoRoute(
            path: '/member/payments',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberPaymentsView()),
          ),
          GoRoute(
            path: '/member/progress',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberProgressView()),
          ),
          GoRoute(
            path: '/member/notifications',
            pageBuilder: (context, state) => const NoTransitionPage(child: MemberNotificationsView()),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => const NoTransitionPage(child: DashboardView()),
          ),
          GoRoute(
            path: '/members',
            pageBuilder: (context, state) => const NoTransitionPage(child: MembersView()),
          ),
          GoRoute(
            path: '/notifications',
            pageBuilder: (context, state) => NoTransitionPage(
              child: NotificationsView(initialMemberId: state.uri.queryParameters['memberId']),
            ),
          ),
          GoRoute(
            path: '/whatsapp',
            redirect: (context, state) => '/notifications',
          ),
          GoRoute(
            path: '/memberships',
            pageBuilder: (context, state) => const NoTransitionPage(child: MembershipsView()),
          ),
          GoRoute(
            path: '/attendance',
            pageBuilder: (context, state) => const NoTransitionPage(child: AttendanceTerminalView()),
          ),
          GoRoute(
            path: '/payments',
            pageBuilder: (context, state) => const NoTransitionPage(child: PaymentsView()),
          ),
          GoRoute(
            path: '/trainers',
            pageBuilder: (context, state) => const NoTransitionPage(child: TrainersView()),
          ),
          GoRoute(
            path: '/workouts',
            pageBuilder: (context, state) => const NoTransitionPage(child: WorkoutLibraryView()),
          ),
          GoRoute(
            path: '/workout-library',
            pageBuilder: (context, state) => const NoTransitionPage(child: WorkoutLibraryView()),
          ),
          GoRoute(
            path: '/workout-scheduler',
            pageBuilder: (context, state) => const NoTransitionPage(child: WorkoutSchedulerView()),
          ),
          GoRoute(
            path: '/fitness-progress',
            pageBuilder: (context, state) => const NoTransitionPage(child: FitnessProgressView()),
          ),
          GoRoute(
            path: '/staff',
            pageBuilder: (context, state) => const NoTransitionPage(child: StaffView()),
          ),
          GoRoute(
            path: '/reports',
            pageBuilder: (context, state) => const NoTransitionPage(child: ReportsView()),
          ),
          GoRoute(
            path: '/branches',
            pageBuilder: (context, state) => const NoTransitionPage(child: BranchesView()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => const NoTransitionPage(child: SettingsView()),
          ),
        ],
      ),
    ],
  );
});
