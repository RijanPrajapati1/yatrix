import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/features/home/presentation/screens/home_screen.dart';
import 'package:yatrix/features/rides/presentation/screens/rides_screen.dart';

import 'package:yatrix/shared/widgets/app_bottom_navigation.dart';

import 'screens_account.dart';
import 'screens_auth.dart';
import 'screens_places.dart';
import 'screens_ride_flows.dart';
import 'screens_social.dart';

class ShotSpec {
  final Widget Function() build;
  final List<Override> overrides;
  final bool dark;
  final double height;

  const ShotSpec(this.build, {this.overrides = const [], this.dark = false, this.height = 844});
}

/// Wraps a tab screen in the floating tab bar, as the app shell does.
Widget tab(Widget screen, int index) => Scaffold(
      extendBody: true,
      body: screen,
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: index,
        onTap: (_) {},
        onCreate: () {},
        createLabel: 'Create ride',
        items: const [
          AppBottomNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
          AppBottomNavItem(icon: Icons.pedal_bike, activeIcon: Icons.pedal_bike, label: 'Rides'),
          AppBottomNavItem(icon: Icons.groups_outlined, activeIcon: Icons.groups_rounded, label: 'Community'),
          AppBottomNavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
        ],
      ),
    );

final _core = <String, ShotSpec>{
  'home': ShotSpec(() => tab(const HomeScreen(), 0)),
  'home_long': ShotSpec(() => tab(const HomeScreen(), 0), height: 2000),
  'home_dark': ShotSpec(() => tab(const HomeScreen(), 0), dark: true),
  'rides': ShotSpec(() => tab(const RidesScreen(), 1)),
};

/// Every screen, keyed by shot name. Each feature group keeps its own map
/// in its own file.
final screens = <String, ShotSpec>{
  ..._core,
  ...authScreens,
  ...rideFlowScreens,
  ...socialScreens,
  ...accountScreens,
  ...placesScreens,
};
