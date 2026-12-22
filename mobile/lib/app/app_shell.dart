import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/enums/dashboard_category.dart';
import '../shared/widgets/app_bottom_navigation.dart';
import 'providers/dashboard_category_provider.dart';
import 'router/route_names.dart';

/// Authenticated app shell hosting the floating tab bar, whose center
/// button creates a ride (or trek/hike) for the active dashboard, the app's
/// main action. The activity dashboard is switched from the tabs at the top
/// of Home. Each tab keeps its own navigation stack via
/// [StatefulShellRoute.indexedStack].
class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(selectedDashboardCategoryProvider);

    return Scaffold(
      // Screens scroll behind the frosted bar.
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        onCreate: () => context.push(RouteNames.createRide),
        createLabel: 'Create ${category.activitySingular.toLowerCase()}',
        items: [
          const AppBottomNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Home',
          ),
          AppBottomNavItem(
            icon: category.icon,
            activeIcon: category.icon,
            label: category.activityNoun,
          ),
          const AppBottomNavItem(
            icon: Icons.groups_outlined,
            activeIcon: Icons.groups_rounded,
            label: 'Community',
          ),
          const AppBottomNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
