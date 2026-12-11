import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../auth/auth_provider.dart';

class MemberShellView extends ConsumerWidget {
  final Widget child;
  final String currentLocation;

  const MemberShellView({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  static const List<({String label, String route, IconData icon})> _navItems = [
    (label: 'Home', route: '/member', icon: Icons.home_outlined),
    (label: 'Workouts', route: '/member/workouts', icon: Icons.fitness_center_rounded),
    (label: 'Membership', route: '/member/membership', icon: Icons.card_membership_outlined),
    (label: 'Payments', route: '/member/payments', icon: Icons.receipt_long_outlined),
    (label: 'Progress', route: '/member/progress', icon: Icons.trending_up_rounded),
    (label: 'Alerts', route: '/member/notifications', icon: Icons.notifications_active_outlined),
  ];

  int _selectedIndex() {
    for (int i = _navItems.length - 1; i >= 0; i--) {
      if (currentLocation == _navItems[i].route ||
          (i > 0 && currentLocation.startsWith(_navItems[i].route))) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final auth = ref.watch(authProvider);
    final isWide = MediaQuery.of(context).size.width >= 900;
    final selectedIdx = _selectedIndex();

    return Scaffold(
      backgroundColor: AppColors.background(isDark),
      appBar: AppBar(
        backgroundColor: AppColors.surface(isDark),
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(6)),
              child: Center(
                child: Text(
                  'G',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: ThemeData.estimateBrightnessForColor(primary) == Brightness.light
                        ? const Color(0xFF0A0A0A)
                        : Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GIMXSOFT Member App',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary(isDark)),
                  ),
                  Text(
                    auth.tenant?.name ?? 'Member Companion',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted(isDark)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
          IconButton(
            tooltip: 'Sign out & Deregister Device',
            icon: const Icon(Icons.logout_rounded, size: 20),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: AppColors.surface(isDark),
                  selectedIndex: selectedIdx,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (idx) => context.go(_navItems[idx].route),
                  destinations: _navItems
                      .map((n) => NavigationRailDestination(
                            icon: Icon(n.icon),
                            label: Text(n.label),
                          ))
                      .toList(),
                ),
                VerticalDivider(width: 1, color: AppColors.border(isDark)),
                Expanded(child: child),
              ],
            )
          : child,
      bottomNavigationBar: isWide
          ? null
          : BottomNavigationBar(
              currentIndex: selectedIdx,
              type: BottomNavigationBarType.fixed,
              backgroundColor: AppColors.surface(isDark),
              selectedItemColor: primary,
              unselectedItemColor: AppColors.textMuted(isDark),
              selectedFontSize: 11,
              unselectedFontSize: 10,
              onTap: (idx) => context.go(_navItems[idx].route),
              items: _navItems
                  .map((n) => BottomNavigationBarItem(icon: Icon(n.icon, size: 20), label: n.label))
                  .toList(),
            ),
    );
  }
}
