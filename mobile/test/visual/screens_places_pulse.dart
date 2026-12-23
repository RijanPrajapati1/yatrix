import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/core/location/location_service.dart';
import 'package:yatrix/core/utils/geo.dart';
import 'package:yatrix/features/pulse/data/activity_repository.dart';
import 'package:yatrix/features/pulse/domain/activity_record.dart';
import 'package:yatrix/features/pulse/domain/activity_session.dart';
import 'package:yatrix/features/pulse/domain/activity_stats.dart';
import 'package:yatrix/features/pulse/domain/activity_type.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/pulse_providers.dart';
import 'package:yatrix/features/pulse/presentation/providers/tracking_controller.dart';
import 'package:yatrix/features/pulse/presentation/screens/activity_detail_screen.dart';
import 'package:yatrix/features/pulse/presentation/screens/pulse_hub_screen.dart';
import 'package:yatrix/features/pulse/presentation/screens/tracking_screen.dart';
import 'package:yatrix/features/pulse/services/activity_sync_service.dart';
import 'package:yatrix/features/pulse/services/location_source.dart';

import 'screens.dart';

class _NoopSync extends SyncController {
  _NoopSync(super.ref);
  @override
  Future<SyncResult> sync() async => const SyncResult();
}

class _OfflineSync extends SyncController {
  _OfflineSync(super.ref) {
    state = const SyncState(last: SyncResult(offline: true));
  }
  @override
  Future<SyncResult> sync() async => const SyncResult(offline: true);
}

class _NoSource implements LocationSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A tracking session frozen in [shown] state, with a fixed stopwatch.
class _FakeTracking extends TrackingController {
  final Duration shown;
  _FakeTracking(TrackingState initial, {this.shown = Duration.zero}) : super(_NoSource()) {
    state = initial;
  }
  @override
  Duration elapsed() => shown;
}

class _FakeRepo implements ActivityRepository {
  @override
  Future<List<TrackPoint>> route(ActivityRecord record) async => _route;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Opens [child] on top of an empty route, so it shows its back button.
/// Also stands in for the plugins the sync controller and the map use.
class _Pushed extends StatefulWidget {
  final Widget child;
  const _Pushed(this.child);

  static final _ready = () {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
      MockStreamHandler.inline(onListen: (arguments, events) {}),
    );
    // The map's tile cache asks for a cache folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
    return true;
  }();

  @override
  State<_Pushed> createState() => _PushedState();
}

class _PushedState extends State<_Pushed> {
  @override
  void initState() {
    super.initState();
    assert(_Pushed._ready);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).push(PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => widget.child,
        transitionDuration: Duration.zero,
      ));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

DateTime _at(int daysAgo, int hour, int minute) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
}

// A loop north of Kathmandu.
final _route = [
  for (final (lat, lng) in const [
    (27.7172, 85.3240), (27.7230, 85.3262), (27.7301, 85.3301), (27.7365, 85.3355), (27.7420, 85.3420),
    (27.7461, 85.3502), (27.7440, 85.3590), (27.7380, 85.3631), (27.7310, 85.3602), (27.7255, 85.3530),
    (27.7210, 85.3440), (27.7180, 85.3340),
  ])
    TrackPoint(latitude: lat, longitude: lng, timestamp: DateTime(2026)),
];

final _records = [
  ActivityRecord(
    id: 'a1',
    type: ActivityType.cycling,
    startTime: _at(0, 5, 4),
    status: RecordStatus.finished,
    syncStatus: SyncStatus.pending,
    durationSec: 2 * 3600 + 58 * 60 + 10,
    distanceKm: 32.4,
    averageSpeedKmh: 10.9,
    maxSpeedKmh: 48.2,
    averagePaceMinKm: 5.5,
    calories: 1140,
    elevationGainM: 812,
  ),
  ActivityRecord(
    id: 'a2',
    type: ActivityType.running,
    startTime: _at(1, 6, 30),
    status: RecordStatus.finished,
    syncStatus: SyncStatus.synced,
    durationSec: 46 * 60 + 42,
    distanceKm: 8.2,
    averageSpeedKmh: 10.5,
    maxSpeedKmh: 14.1,
    averagePaceMinKm: 5.68,
    steps: 7420,
    calories: 610,
    elevationGainM: 64,
  ),
  ActivityRecord(
    id: 'a3',
    type: ActivityType.walking,
    startTime: _at(2, 17, 45),
    status: RecordStatus.finished,
    syncStatus: SyncStatus.failed,
    lastError: 'Server unavailable, will retry',
    durationSec: 52 * 60,
    distanceKm: 4.1,
    steps: 6240,
    calories: 210,
  ),
  ActivityRecord(
    id: 'a4',
    type: ActivityType.cycling,
    startTime: _at(12, 7, 10),
    status: RecordStatus.finished,
    syncStatus: SyncStatus.synced,
    durationSec: 2 * 3600 + 31 * 60 + 44,
    distanceKm: 24.0,
  ),
];

final _unfinished = ActivityRecord(
  id: 'u1',
  type: ActivityType.cycling,
  startTime: _at(0, 6, 15),
  durationSec: 42 * 60,
  distanceKm: 11.8,
);

const _here = UserLocation(point: GeoPoint(27.7172, 85.3240), label: 'Here', isApproximate: false);

const _liveStats = ActivityStats(
  distanceKm: 14.62,
  duration: Duration(hours: 1, minutes: 12, seconds: 46),
  currentSpeedKmh: 12.1,
  averageSpeedKmh: 11.9,
  maxSpeedKmh: 38.4,
  currentPaceMinKm: 4.98,
  averagePaceMinKm: 5.03,
  elevationGainM: 418,
  caloriesEstimated: 640,
);

List<Override> _pulse({
  List<ActivityRecord>? history,
  ActivityRecord? unfinished,
  bool offline = false,
  TrackingState tracking = const TrackingState(),
  Duration elapsed = Duration.zero,
}) =>
    [
      syncControllerProvider.overrideWith((ref) => offline ? _OfflineSync(ref) : _NoopSync(ref)),
      locationSourceProvider.overrideWithValue(_NoSource()),
      trackingControllerProvider.overrideWith((ref) => _FakeTracking(tracking, shown: elapsed)),
      activityHistoryProvider.overrideWith((ref) async => history ?? _records),
      unfinishedActivityProvider.overrideWith((ref) async => unfinished),
      activityRepositoryProvider.overrideWith((ref) async => _FakeRepo()),
      activityDetailProvider.overrideWith((ref, id) async => _records.where((r) => r.id == id).firstOrNull),
      currentLocationProvider.overrideWith((ref) async => _here),
    ];

final _recording = TrackingState(
  status: SessionStatus.active,
  type: ActivityType.cycling,
  stats: _liveStats,
  route: _route.take(6).toList(),
  lastFix: _route[5],
  startedAt: _at(0, 5, 4),
);

/// Pulse hub, record activity and activity detail (`pulse_`).
final pulseShots = <String, ShotSpec>{
  'pulse_hub': ShotSpec(() => const _Pushed(PulseHubScreen()), overrides: _pulse()),
  'pulse_hub_dark': ShotSpec(() => const _Pushed(PulseHubScreen()), overrides: _pulse(), dark: true),
  'pulse_hub_offline_recovery': ShotSpec(
    () => const _Pushed(PulseHubScreen()),
    overrides: _pulse(offline: true, unfinished: _unfinished),
    height: 1100,
  ),
  'pulse_hub_recovery_dark': ShotSpec(
    () => const _Pushed(PulseHubScreen()),
    overrides: _pulse(offline: true, unfinished: _unfinished),
    dark: true,
  ),
  'pulse_hub_empty': ShotSpec(() => const _Pushed(PulseHubScreen()), overrides: _pulse(history: const [])),
  'pulse_hub_tracking': ShotSpec(
    () => const _Pushed(PulseHubScreen()),
    overrides: _pulse(tracking: _recording),
  ),
  'pulse_track_idle': ShotSpec(() => const _Pushed(TrackingScreen()), overrides: _pulse()),
  'pulse_track_idle_dark': ShotSpec(() => const _Pushed(TrackingScreen()), overrides: _pulse(), dark: true),
  'pulse_track_issue': ShotSpec(
    () => const _Pushed(TrackingScreen()),
    overrides: _pulse(tracking: const TrackingState(issue: TrackingIssue.permissionDeniedForever)),
  ),
  'pulse_track_recording': ShotSpec(
    () => const _Pushed(TrackingScreen()),
    overrides: _pulse(tracking: _recording, elapsed: const Duration(hours: 1, minutes: 12, seconds: 46)),
  ),
  'pulse_track_paused_dark': ShotSpec(
    () => const _Pushed(TrackingScreen()),
    overrides: _pulse(
      tracking: _recording.copyWith(status: SessionStatus.paused),
      elapsed: const Duration(minutes: 42, seconds: 5),
    ),
    dark: true,
  ),
  'pulse_track_small': ShotSpec(
    () => const _Pushed(TrackingScreen()),
    overrides: _pulse(tracking: _recording, elapsed: const Duration(hours: 1, minutes: 12, seconds: 46)),
    height: 667,
  ),
  'pulse_summary': ShotSpec(
    () => const _Pushed(TrackingScreen()),
    overrides: _pulse(
      tracking: TrackingState(
        status: SessionStatus.finished,
        type: ActivityType.cycling,
        stats: _liveStats,
        route: _route,
        startedAt: _at(0, 5, 4),
      ),
    ),
  ),
  'pulse_activity': ShotSpec(() => const _Pushed(ActivityDetailScreen(activityId: 'a1')), overrides: _pulse()),
  'pulse_activity_long': ShotSpec(
    () => const _Pushed(ActivityDetailScreen(activityId: 'a3')),
    overrides: _pulse(),
    height: 1400,
  ),
  'pulse_activity_dark': ShotSpec(
    () => const _Pushed(ActivityDetailScreen(activityId: 'a2')),
    overrides: _pulse(),
    dark: true,
  ),
};
