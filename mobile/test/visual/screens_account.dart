import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show Finder, find;
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/core/enums/ride_enums.dart';
import 'package:yatrix/features/authentication/presentation/providers/auth_providers.dart';
import 'package:yatrix/features/feedback/domain/entities/user_feedback.dart';
import 'package:yatrix/features/feedback/domain/repositories/feedback_repository.dart';
import 'package:yatrix/features/feedback/presentation/providers/feedback_providers.dart';
import 'package:yatrix/features/feedback/presentation/screens/feedback_screen.dart';
import 'package:yatrix/features/profile/domain/entities/follow_connection.dart';
import 'package:yatrix/features/profile/domain/entities/user_preferences.dart';
import 'package:yatrix/features/profile/domain/entities/user_profile.dart';
import 'package:yatrix/features/profile/domain/repositories/user_repository.dart';
import 'package:yatrix/features/profile/presentation/providers/profile_providers.dart';
import 'package:yatrix/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:yatrix/features/profile/presentation/screens/profile_screen.dart';
import 'package:yatrix/features/profile/presentation/widgets/follow_list_sheet.dart';
import 'package:yatrix/core/network/paginated.dart';
import 'package:yatrix/features/ride_requests/domain/entities/ride_request.dart';
import 'package:yatrix/features/rides/presentation/providers/ride_providers.dart';
import 'package:yatrix/features/settings/presentation/screens/settings_screen.dart';
import 'package:yatrix/features/superadmin/presentation/providers/superadmin_providers.dart';
import 'package:yatrix/features/superadmin/presentation/screens/superadmin_dashboard_screen.dart';

import 'screens.dart';
import 'screenshots_test.dart';

/// A screen pushed on top of another, so its app bar shows a back button.
Widget _pushed(Widget screen) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        MaterialPageRoute<void>(builder: (_) => screen),
      ],
    );

/// Shows [screen] and opens a sheet over it after the first frame.
class _WithSheet extends StatefulWidget {
  final Widget screen;
  final void Function(BuildContext context) open;

  const _WithSheet({required this.screen, required this.open});

  @override
  State<_WithSheet> createState() => _WithSheetState();
}

class _WithSheetState extends State<_WithSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.open(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.screen;
}

/// Shows [screen], then runs [action] once its data has loaded, e.g. to
/// open a dialog by pressing the button that shows it.
class _Later extends StatefulWidget {
  final Widget screen;
  final void Function() action;

  const _Later({required this.screen, required this.action});

  @override
  State<_Later> createState() => _LaterState();
}

class _LaterState extends State<_Later> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted) widget.action();
    });
  }

  @override
  Widget build(BuildContext context) => widget.screen;
}

/// Presses the nearest tappable thing around the first match of [finder].
void _press(Finder finder) {
  final element = finder.evaluate().first;
  final inside = find.descendant(of: finder.first, matching: find.byType(InkWell)).evaluate();
  final button = inside.isNotEmpty ? inside.first.widget as InkWell : element.findAncestorWidgetOfExactType<InkWell>()!;
  button.onTap!();
}

void _tab(int index) => DefaultTabController.of(find.byType(TabBar).evaluate().first).index = index;

final _sita = UserProfile(
  id: 'u1',
  name: 'Sita Rai',
  email: '',
  avatarUrl: '',
  bio: 'Organizing sunrise climbs around the valley since 2021. Tea at the top is mandatory.',
  location: 'Lalitpur',
  experienceLevel: ExperienceLevel.advanced,
  preferredRideType: RideType.road,
  cyclingInterests: const ['Road cycling', 'Sunrise rides', 'Hiking'],
  totalRides: 64,
  completedRides: 58,
  followersCount: 1240,
  followingCount: 402,
);

final _privateRider = UserProfile(
  id: 'u2',
  name: 'Pemba Sherpa',
  email: '',
  avatarUrl: '',
  bio: '',
  location: '',
  experienceLevel: ExperienceLevel.pro,
  preferredRideType: RideType.mountain,
  cyclingInterests: const [],
  totalRides: 0,
  completedRides: 0,
  followersCount: 88,
  followingCount: 41,
  isFollowing: true,
  isPrivate: true,
);

FollowConnection _conn(String id, String name, String where, {bool following = false}) => FollowConnection(
      id: id,
      name: name,
      avatarUrl: '',
      location: where,
      isFollowing: following,
      followedAt: DateTime(2026, 11, 2),
    );

/// Serves followers and following lists for the sheet.
class _FollowRepository implements UserRepository {
  @override
  Future<Paginated<FollowConnection>> getFollowers(String userId, {String? cursor}) async => Paginated(items: [
        _conn('r1', 'Bikash Gurung', 'Pokhara'),
        _conn('u1', 'Sita Rai', 'Lalitpur', following: true),
        _conn('u2', 'Pemba Sherpa', 'Kathmandu', following: true),
        _conn('r3', 'Anjali Karki', 'Kathmandu'),
        _conn('r4', 'Nima Lama', 'Lalitpur'),
      ]);

  @override
  Future<Paginated<FollowConnection>> getFollowing(String userId, {String? cursor}) async => Paginated(items: [
        _conn('u1', 'Sita Rai', 'Lalitpur', following: true),
        _conn('u2', 'Pemba Sherpa', 'Kathmandu', following: true),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoFeedbackRepository implements FeedbackRepository {
  @override
  Future<UserFeedback> send({required String message, FeedbackCategory? category, int? rating}) async =>
      throw UnimplementedError();
}

final _feedback = UserFeedback(
  id: 'f1',
  category: FeedbackCategory.idea,
  rating: 4,
  message: 'Love it',
  status: FeedbackStatus.open,
  createdAt: DateTime(2026, 12, 20),
);

/// A feedback form that has already been sent.
class _SentController extends FeedbackController {
  _SentController() : super(_NoFeedbackRepository()) {
    state = AsyncValue.data(_feedback);
  }
}

List<Override> _myProfile({bool noRides = false}) => [
      currentUserIdProvider.overrideWithValue('me'),
      profileProvider('me').overrideWith((ref) async => me),
      userOrganizedRidesProvider('me').overrideWith((ref) async => noRides ? [] : rides.take(2).toList()),
    ];

List<Override> _rider(UserProfile profile) => [
      currentUserIdProvider.overrideWithValue('me'),
      profileProvider(profile.id).overrideWith((ref) async => profile),
      userOrganizedRidesProvider(profile.id).overrideWith((ref) async => rides.skip(1).take(2).toList()),
    ];

final _prefs = [userPreferencesProvider.overrideWith((ref) async => const UserPreferences(pushCommunityActivity: false))];

final _feedbackOverrides = [feedbackRepositoryProvider.overrideWithValue(_NoFeedbackRepository())];

RideRequest _request(String id, String name, String ride, RideRequestStatus status) => RideRequest(
      id: id,
      rideId: 'r$id',
      rideTitle: ride,
      userId: 'u$id',
      userName: name,
      userAvatarUrl: '',
      userBio: '',
      experienceLevel: ExperienceLevel.intermediate,
      requestedAt: DateTime(2026, 12, 20),
      status: status,
    );

List<Override> _admin() => [
      superadminAllUsersProvider.overrideWith((ref) async => [
            _sita,
            rider('r1', 'Bikash Gurung', 'Pokhara'),
            rider('r2', 'Nima Lama', 'Lalitpur'),
            rider('r3', 'Anjali Karki', 'Kathmandu'),
            me,
          ]),
      superadminAllRidesProvider.overrideWith((ref) async => rides),
      superadminAllRequestsProvider.overrideWith((ref) async => [
            _request('1', 'Bikash Gurung', 'Nagarkot Sunrise Ride', RideRequestStatus.pending),
            _request('2', 'Nima Lama', 'Nagarkot Sunrise Ride', RideRequestStatus.pending),
            _request('3', 'Anjali Karki', 'Shivapuri Trail Loop', RideRequestStatus.approved),
          ]),
      superadminAllPostsProvider.overrideWith((ref) async => posts),
    ];

/// Screenshots for this feature group; see screenshots_test.dart.
final accountScreens = <String, ShotSpec>{
  'acct_profile': ShotSpec(() => tab(const ProfileScreen(userId: 'me'), 3), overrides: _myProfile()),
  'acct_profile_long': ShotSpec(() => tab(const ProfileScreen(userId: 'me'), 3), overrides: _myProfile(), height: 1300),
  'acct_profile_dark': ShotSpec(() => tab(const ProfileScreen(userId: 'me'), 3), overrides: _myProfile(), dark: true),
  'acct_profile_norides': ShotSpec(
    () => tab(const ProfileScreen(userId: 'me'), 3),
    overrides: _myProfile(noRides: true),
    height: 1200,
  ),
  'acct_profile_rider': ShotSpec(() => _pushed(const ProfileScreen(userId: 'u1')), overrides: _rider(_sita), height: 1300),
  'acct_profile_rider_dark': ShotSpec(() => _pushed(const ProfileScreen(userId: 'u1')), overrides: _rider(_sita), dark: true),
  'acct_profile_private': ShotSpec(() => _pushed(const ProfileScreen(userId: 'u2')), overrides: _rider(_privateRider)),
  'acct_follow_sheet': ShotSpec(
    () => _WithSheet(
      screen: tab(const ProfileScreen(userId: 'me'), 3),
      open: (context) => showFollowListSheet(context, userId: 'me', type: FollowListType.followers),
    ),
    overrides: [..._myProfile(), userRepositoryProvider.overrideWithValue(_FollowRepository())],
  ),
  'acct_follow_sheet_dark': ShotSpec(
    () => _WithSheet(
      screen: tab(const ProfileScreen(userId: 'me'), 3),
      open: (context) => showFollowListSheet(context, userId: 'me', type: FollowListType.following),
    ),
    overrides: [..._myProfile(), userRepositoryProvider.overrideWithValue(_FollowRepository())],
    dark: true,
  ),
  'acct_edit_profile': ShotSpec(() => _pushed(const EditProfileScreen())),
  'acct_edit_profile_long': ShotSpec(() => _pushed(const EditProfileScreen()), height: 1700),
  'acct_edit_profile_dark': ShotSpec(() => _pushed(const EditProfileScreen()), dark: true),
  'acct_settings': ShotSpec(() => _pushed(const SettingsScreen()), overrides: _prefs),
  'acct_settings_long': ShotSpec(() => _pushed(const SettingsScreen()), overrides: _prefs, height: 1500),
  'acct_settings_dark': ShotSpec(() => _pushed(const SettingsScreen()), overrides: _prefs, dark: true, height: 1500),
  'acct_feedback': ShotSpec(() => _pushed(const FeedbackScreen()), overrides: _feedbackOverrides),
  'acct_feedback_dark': ShotSpec(() => _pushed(const FeedbackScreen()), overrides: _feedbackOverrides, dark: true),
  'acct_feedback_sent': ShotSpec(
    () => _pushed(const FeedbackScreen()),
    overrides: [feedbackControllerProvider.overrideWith((ref) => _SentController())],
  ),
  'acct_settings_help': ShotSpec(
    () => _Later(screen: _pushed(const SettingsScreen()), action: () => _press(find.text('Help & Support'))),
    overrides: _prefs,
    height: 1500,
  ),
  'acct_settings_about': ShotSpec(
    () => _Later(screen: _pushed(const SettingsScreen()), action: () => _press(find.text('About YatriX'))),
    overrides: _prefs,
    height: 1500,
  ),
  'acct_settings_logout': ShotSpec(
    () => _Later(screen: _pushed(const SettingsScreen()), action: () => _press(find.text('Log Out'))),
    overrides: _prefs,
    height: 1500,
  ),
  'acct_settings_delete': ShotSpec(
    () => _Later(screen: _pushed(const SettingsScreen()), action: () => _press(find.text('Delete Account'))),
    overrides: _prefs,
    height: 1500,
    dark: true,
  ),
  'acct_superadmin_rides': ShotSpec(
    () => _Later(screen: const SuperadminDashboardScreen(), action: () => _tab(1)),
    overrides: _admin(),
  ),
  'acct_superadmin_requests': ShotSpec(
    () => _Later(screen: const SuperadminDashboardScreen(), action: () => _tab(2)),
    overrides: _admin(),
  ),
  'acct_superadmin_posts': ShotSpec(
    () => _Later(screen: const SuperadminDashboardScreen(), action: () => _tab(3)),
    overrides: _admin(),
    dark: true,
  ),
  'acct_superadmin_confirm': ShotSpec(
    () => _Later(screen: const SuperadminDashboardScreen(), action: () => _press(find.byTooltip('Remove rider'))),
    overrides: _admin(),
  ),
  'acct_superadmin': ShotSpec(() => const SuperadminDashboardScreen(), overrides: _admin()),
  'acct_superadmin_dark': ShotSpec(() => const SuperadminDashboardScreen(), overrides: _admin(), dark: true),
};
