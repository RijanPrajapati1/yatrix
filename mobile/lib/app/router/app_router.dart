import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';
import 'package:logarte/logarte.dart';

import '../../core/debug/app_logarte.dart';

import '../../features/superadmin/presentation/screens/superadmin_dashboard_screen.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/authentication/presentation/screens/forgot_password_screen.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/register_screen.dart';
import '../../features/community/presentation/screens/community_screen.dart';
import '../../features/community/presentation/screens/post_detail_screen.dart';
import '../../features/create_ride/presentation/screens/create_ride_screen.dart';
import '../../features/explore/presentation/screens/explore_screen.dart';
import '../../features/feedback/presentation/screens/feedback_screen.dart';
import '../../features/explore/presentation/screens/place_details_screen.dart';
import '../../features/explore/presentation/screens/saved_places_screen.dart';
import '../../features/explore/presentation/screens/share_place_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/messages/presentation/screens/chat_screen.dart';
import '../../features/messages/presentation/screens/conversations_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/providers/onboarding_providers.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/ride_requests/presentation/screens/ride_requests_screen.dart';
import '../../features/rides/presentation/screens/my_rides_screen.dart';
import '../../features/rides/presentation/screens/ride_details_screen.dart';
import '../../features/rides/presentation/screens/ride_participants_screen.dart';
import '../../features/rides/presentation/screens/rides_screen.dart';
import '../../features/journeys/presentation/screens/journey_detail_screen.dart';
import '../../features/journeys/presentation/screens/journeys_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/pulse/presentation/screens/activity_detail_screen.dart';
import '../../features/pulse/presentation/screens/pulse_hub_screen.dart';
import '../../features/pulse/presentation/screens/tracking_screen.dart';
import '../app_shell.dart';
import '../splash_screen.dart';
import 'route_names.dart';

/// Created once for the app's lifetime. Rebuilding the router on every auth
/// change would recreate the current screen and wipe what the user typed
/// (for example after a failed login). Instead, [refresh] re-runs `redirect`
/// only when something that affects navigation changes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    authControllerProvider.select((auth) => (auth.status, auth.user?.isSuperadmin)),
    (_, _) => refresh.value++,
  );
  ref.listen(onboardingCompleteProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: RouteNames.splash,
    refreshListenable: refresh,
    observers: [
      if (logarteEnabled) LogarteNavigatorObserver(logarte),
      // A new observer per router: one observer can't watch two navigators.
      if (kDebugMode) DebugConsoleRouteObserver(DebugConsole.instance),
    ],
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final onboardingAsync = ref.read(onboardingCompleteProvider);
      final location = state.matchedLocation;
      final isAuthRoute = location == RouteNames.login ||
          location == RouteNames.register ||
          location == RouteNames.forgotPassword;
      final isOnboardingRoute = location == RouteNames.onboarding;
      final isSplash = location == RouteNames.splash;

      if (authState.status == AuthStatus.unknown || onboardingAsync.isLoading) {
        return isSplash ? null : RouteNames.splash;
      }

      final onboardingDone = onboardingAsync.value ?? false;
      if (!onboardingDone) {
        return isOnboardingRoute ? null : RouteNames.onboarding;
      }

      final authenticated = authState.status == AuthStatus.authenticated;
      if (!authenticated) {
        return isAuthRoute ? null : RouteNames.login;
      }

      final isSuperadmin = authState.user?.isSuperadmin ?? false;
      final isSuperadminRoute = location == RouteNames.superadmin;
      const riderShellRoots = {
        RouteNames.home,
        RouteNames.rides,
        RouteNames.community,
        RouteNames.profile,
      };

      if (isSuperadmin) {
        // Superadmins can still drill into a rider/ride/post's detail page (pushed
        // on top of the dashboard) to review it before moderating — only the
        // rider bottom-nav tabs themselves are off-limits.
        final blocked = isSplash || isOnboardingRoute || isAuthRoute || riderShellRoots.contains(location);
        return blocked ? RouteNames.superadmin : null;
      }
      if (isSuperadminRoute) {
        return RouteNames.home;
      }

      if (isSplash || isOnboardingRoute || isAuthRoute) {
        return RouteNames.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: RouteNames.splash, builder: (context, state) => const SplashScreen()),
      GoRoute(path: RouteNames.superadmin, builder: (context, state) => const SuperadminDashboardScreen()),
      GoRoute(path: RouteNames.onboarding, builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: RouteNames.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: RouteNames.register, builder: (context, state) => const RegisterScreen()),
      GoRoute(path: RouteNames.forgotPassword, builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(path: RouteNames.createRide, builder: (context, state) => const CreateRideScreen()),
      GoRoute(
        path: RouteNames.editRide,
        builder: (context, state) => EditRideScreen(rideId: state.pathParameters['id']!),
      ),
      GoRoute(path: RouteNames.myRides, builder: (context, state) => const MyRidesScreen()),
      GoRoute(
        path: RouteNames.rideDetails,
        builder: (context, state) => RideDetailsScreen(rideId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RouteNames.rideParticipants,
        builder: (context, state) => RideParticipantsScreen(rideId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RouteNames.rideRequests,
        builder: (context, state) => RideRequestsScreen(rideId: state.pathParameters['id']!),
      ),
      GoRoute(path: RouteNames.notifications, builder: (context, state) => const NotificationsScreen()),
      GoRoute(
        path: RouteNames.communityPost,
        builder: (context, state) => PostDetailScreen(postId: state.pathParameters['postId']!),
      ),
      // Must be declared before RouteNames.userProfile ('/profile/:userId'):
      // go_router matches sibling routes in declaration order, and the
      // wildcard would otherwise swallow '/profile/edit' as userId='edit'.
      GoRoute(path: RouteNames.editProfile, builder: (context, state) => const EditProfileScreen()),
      GoRoute(
        path: RouteNames.userProfile,
        builder: (context, state) => ProfileScreen(userId: state.pathParameters['userId']!),
      ),
      GoRoute(path: RouteNames.settings, builder: (context, state) => const SettingsScreen()),
      GoRoute(path: RouteNames.feedback, builder: (context, state) => const FeedbackScreen()),
      GoRoute(path: RouteNames.journeys, builder: (context, state) => const JourneysScreen()),
      GoRoute(
        path: RouteNames.journey,
        builder: (context, state) => JourneyDetailScreen(journeyId: state.pathParameters['id']!),
      ),
      GoRoute(path: RouteNames.pulse, builder: (context, state) => const PulseHubScreen()),
      GoRoute(path: RouteNames.pulseTrack, builder: (context, state) => const TrackingScreen()),
      GoRoute(
        path: RouteNames.pulseActivity,
        builder: (context, state) => ActivityDetailScreen(activityId: state.pathParameters['id']!),
      ),
      GoRoute(path: RouteNames.explore, builder: (context, state) => const ExploreScreen()),
      GoRoute(path: RouteNames.savedPlaces, builder: (context, state) => const SavedPlacesScreen()),
      GoRoute(path: RouteNames.sharePlace, builder: (context, state) => const SharePlaceScreen()),
      GoRoute(
        path: RouteNames.editPlace,
        builder: (context, state) => EditPlaceScreen(placeId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RouteNames.placeDetails,
        builder: (context, state) => PlaceDetailsScreen(placeId: state.pathParameters['id']!),
      ),
      GoRoute(path: RouteNames.messages, builder: (context, state) => const ConversationsScreen()),
      GoRoute(
        path: RouteNames.conversation,
        builder: (context, state) => ChatScreen(conversationId: state.pathParameters['conversationId']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RouteNames.home, builder: (context, state) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RouteNames.rides, builder: (context, state) => const RidesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RouteNames.community, builder: (context, state) => const CommunityScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.profile,
              builder: (context, state) => ProfileScreen(userId: ref.read(currentUserIdProvider)),
            ),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
