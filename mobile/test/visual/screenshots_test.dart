// Renders screens with fake data to PNGs, for checking the UI by eye.
//
//   SHOTS_DIR=/some/dir flutter test test/visual/screenshots_test.dart
//
// Skipped unless SHOTS_DIR is set, so it never runs in the normal suite.
// SHOTS_ONLY=login,register limits it to screens whose names start so.
// Shared fakes (me, rides, posts, baseOverrides) live here; add overrides
// per screen in the ShotSpec.
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yatrix/app/providers/app_providers.dart';
import 'package:yatrix/app/theme/app_theme.dart';
import 'package:yatrix/core/enums/ride_enums.dart';
import 'package:yatrix/core/location/location_service.dart';
import 'package:yatrix/features/community/domain/entities/community_post.dart';
import 'package:yatrix/features/community/presentation/providers/community_providers.dart';
import 'package:yatrix/features/explore/presentation/providers/explore_providers.dart';
import 'package:yatrix/features/messages/presentation/providers/message_providers.dart';
import 'package:yatrix/features/notifications/presentation/providers/notification_providers.dart';
import 'package:yatrix/features/profile/domain/entities/user_profile.dart';
import 'package:yatrix/features/profile/presentation/providers/profile_providers.dart';
import 'package:yatrix/features/rides/domain/entities/ride.dart';
import 'package:yatrix/features/rides/presentation/providers/ride_providers.dart';

import '../explore_fakes.dart';
import 'screens.dart';

final shotsDir = Platform.environment['SHOTS_DIR'];

/// Only shoot screens whose name starts with one of these (comma separated).
final shotsOnly = Platform.environment['SHOTS_ONLY']?.split(',');

Future<void> _loadFonts() async {
  final jakarta = FontLoader('PlusJakartaSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    jakarta.addFont(Future.value(ByteData.sublistView(File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync())));
  }
  await jakarta.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(
        File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

final me = UserProfile(
  id: 'me',
  name: 'Aarav Shrestha',
  email: 'aarav@example.com',
  avatarUrl: '',
  bio: 'Weekend climber. Chasing sunrises around the valley.',
  location: 'Kathmandu',
  experienceLevel: ExperienceLevel.intermediate,
  preferredRideType: RideType.mountain,
  cyclingInterests: const ['Mountain biking', 'Sunrise rides', 'Trekking'],
  totalRides: 27,
  completedRides: 19,
  followersCount: 312,
  followingCount: 180,
  isMe: true,
);

UserProfile rider(String id, String name, String where) => UserProfile(
      id: id,
      name: name,
      email: '',
      avatarUrl: '',
      bio: '',
      location: where,
      experienceLevel: ExperienceLevel.advanced,
      preferredRideType: RideType.road,
      cyclingInterests: const [],
      totalRides: 4,
      completedRides: 3,
      followersCount: 10,
      followingCount: 4,
    );

Ride ride(String id, String title, String where, RideDifficulty d, int going, int max,
        {RideJoinStatus status = RideJoinStatus.none, int days = 1}) =>
    Ride(
      id: id,
      title: title,
      description: 'Meet at the gate at dawn. We regroup at every junction and stop for tea at the top.',
      date: DateTime.now().add(Duration(days: days, hours: 2)),
      meetingPoint: where,
      rideType: RideType.road,
      difficulty: d,
      distanceKm: 32,
      durationMinutes: 210,
      organizerId: 'o$id',
      organizerName: 'Sita Rai',
      organizerAvatarUrl: '',
      imageUrl: '',
      participantCount: going,
      maxParticipants: max,
      requirements: const ['Helmet', 'Front and rear lights', 'Water'],
      joinStatus: status,
    );

final rides = [
  ride('1', 'Nagarkot Sunrise Ride', 'Bhaktapur Durbar Square gate', RideDifficulty.moderate, 12, 20),
  ride('2', 'Ring Road Easy Spin', 'Kalanki Chowk', RideDifficulty.easy, 21, 40, status: RideJoinStatus.organizer, days: 5),
  ride('3', 'Shivapuri Trail Loop', 'Budhanilkantha', RideDifficulty.hard, 7, 10, status: RideJoinStatus.pending, days: 3),
  ride('4', 'Champadevi Gravel Climb', 'Pharping bus park', RideDifficulty.hard, 15, 15, status: RideJoinStatus.approved, days: 8),
];

final posts = [
  CommunityPost(
    id: 'p1',
    userId: 'u1',
    userName: 'Sita Rai',
    userAvatarUrl: '',
    time: DateTime.now().subtract(const Duration(hours: 2)),
    text: 'Caught the sunrise over Langtang from the Nagarkot tower. 32 km and worth every climb.',
    likeCount: 48,
    commentCount: 12,
  ),
  CommunityPost(
    id: 'p2',
    userId: 'u2',
    userName: 'Pemba Sherpa',
    userAvatarUrl: '',
    time: DateTime.now().subtract(const Duration(hours: 5)),
    text: 'Heads up: the Shivapuri gate trail is muddy after last night. Take the Budhanilkantha side.',
    likeCount: 23,
    commentCount: 6,
    isLiked: true,
  ),
];

late SharedPreferences prefs;

List<Override> baseOverrides() => [
      sharedPreferencesProvider.overrideWithValue(prefs),
      currentLocationProvider.overrideWith((ref) async => LocationService.fallback),
      placeRepositoryProvider.overrideWithValue(FakePlaceRepository.seeded()),
      currentUserProfileProvider.overrideWith((ref) async => me),
      recommendedRidersProvider.overrideWith(
        (ref) async => [rider('r1', 'Bikash Gurung', 'Pokhara'), rider('r2', 'Nima Lama', 'Lalitpur'), rider('r3', 'Anjali Karki', 'Kathmandu')],
      ),
      unreadNotificationCountProvider.overrideWithValue(3),
      totalUnreadMessagesProvider.overrideWithValue(2),
      upcomingRidesProvider.overrideWith((ref) async => rides),
      filteredRidesProvider.overrideWith((ref) async => rides),
      communityPostsProvider.overrideWith((ref) async => posts),
    ];

Future<void> shoot(WidgetTester tester, String name, Widget screen,
    {List<Override> overrides = const [], bool dark = false, double height = 844}) async {
  tester.view.physicalSize = Size(390 * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 44 * 2, bottom: 34 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 44 * 2, bottom: 34 * 2);
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [...baseOverrides(), ...overrides],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: screen,
        ),
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$shotsDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  final error = tester.takeException();
  if (error != null) stderr.writeln('$name: $error');
}

void main() {
  setUpAll(_loadFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  for (final entry in screens.entries) {
    if (shotsOnly != null && !shotsOnly!.any(entry.key.startsWith)) continue;
    testWidgets(entry.key, (tester) async {
      final spec = entry.value;
      await shoot(tester, entry.key, spec.build(), overrides: spec.overrides, dark: spec.dark, height: spec.height);
    }, skip: shotsDir == null);
  }
}
