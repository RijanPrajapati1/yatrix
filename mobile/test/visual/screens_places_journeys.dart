import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/features/journeys/domain/journey.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_providers.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_tracker.dart';
import 'package:yatrix/features/journeys/presentation/screens/journey_detail_screen.dart';
import 'package:yatrix/features/journeys/presentation/screens/journeys_screen.dart';
import 'package:yatrix/features/journeys/presentation/widgets/journey_form_sheet.dart';
import 'package:yatrix/features/journeys/presentation/widgets/text_prompt_dialog.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/pulse_providers.dart';
import 'package:yatrix/features/pulse/services/activity_sync_service.dart';
import 'package:yatrix/features/pulse/services/location_source.dart';

import 'screens.dart';

class _JourneyNoopSync extends SyncController {
  _JourneyNoopSync(super.ref);
  @override
  Future<SyncResult> sync() async => const SyncResult();
}

class _JourneyNoSource implements LocationSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A tracker frozen in [state0], with no GPS plugin.
class _FrozenTracker extends JourneyTracker {
  _FrozenTracker(JourneyTrackingState state0) : super(_JourneyNoSource(), () => throw UnimplementedError()) {
    state = state0;
  }
}

/// Opens [child] on top of an empty route, so it shows its back button, and
/// stands in for the plugins the sync controller and the map use.
class _JourneyPushed extends StatefulWidget {
  final Widget child;
  const _JourneyPushed(this.child);

  static final _ready = () {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
      MockStreamHandler.inline(onListen: (arguments, events) {}),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
    return true;
  }();

  @override
  State<_JourneyPushed> createState() => _JourneyPushedState();
}

class _JourneyPushedState extends State<_JourneyPushed> {
  @override
  void initState() {
    super.initState();
    assert(_JourneyPushed._ready);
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

/// Runs [open] once the screen is up: a sheet or dialog over the journeys list.
class _OpenOver extends StatefulWidget {
  final void Function(BuildContext context) open;
  const _OpenOver(this.open);

  @override
  State<_OpenOver> createState() => _OpenOverState();
}

class _OpenOverState extends State<_OpenOver> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.open(context));
  }

  @override
  Widget build(BuildContext context) => const JourneysScreen();
}

DateTime _daysAgo(int days, [int hour = 9, int minute = 0]) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days, hour, minute);
}

final _journeys = [
  Journey(
    id: 'j1',
    title: 'Annapurna circuit',
    description: 'Two weeks around the Annapurna massif, teahouse to teahouse.',
    startDate: _daysAgo(3, 7),
    visibility: JourneyVisibility.followers,
    distanceKm: 86.3,
    stopCount: 14,
    syncStatus: SyncStatus.synced,
  ),
  Journey(
    id: 'j2',
    title: 'Langtang Valley',
    startDate: DateTime(2026, 10, 12),
    endDate: DateTime(2026, 10, 17),
    distanceKm: 65,
    stopCount: 22,
    visibility: JourneyVisibility.public,
    syncStatus: SyncStatus.synced,
  ),
  Journey(
    id: 'j3',
    title: 'Pokhara lakeside weekend',
    startDate: DateTime(2026, 9, 6),
    endDate: DateTime(2026, 9, 7),
    distanceKm: 41,
    stopCount: 9,
  ),
  Journey(
    id: 'j4',
    title: 'Bhaktapur heritage walk',
    startDate: DateTime(2026, 8, 23),
    endDate: DateTime(2026, 8, 23),
    distanceKm: 6,
    stopCount: 1,
    syncStatus: SyncStatus.failed,
  ),
];

// Besisahar up the Marsyangdi valley.
final _journeyRoute = [
  for (final (lat, lng) in const [
    (28.2300, 84.3770), (28.2560, 84.3720), (28.2900, 84.3640), (28.3250, 84.3690), (28.3600, 84.3850),
    (28.4050, 84.3950), (28.4500, 84.3900), (28.5000, 84.3700), (28.5250, 84.3350), (28.5500, 84.2900),
    (28.5700, 84.2400), (28.6000, 84.1900),
  ])
    TrackPoint(latitude: lat, longitude: lng, timestamp: DateTime(2026)),
];

final _stops = [
  JourneyStop(
    id: 's1',
    journeyId: 'j1',
    kind: StopKind.note,
    text: 'Slow start, thin air. Tea at High Camp and an early night.',
    recordedAt: _daysAgo(1, 17, 15),
    syncStatus: SyncStatus.synced,
  ),
  JourneyStop(
    id: 's2',
    journeyId: 'j1',
    kind: StopKind.photo,
    text: 'Prayer flags at sunrise',
    lat: 28.5250,
    lng: 84.3350,
    recordedAt: _daysAgo(0, 6, 40),
  ),
  JourneyStop(
    id: 's3',
    journeyId: 'j1',
    kind: StopKind.place,
    placeName: 'Thorong La Pass, 5,416 m',
    lat: 28.5700,
    lng: 84.2400,
    recordedAt: _daysAgo(0, 9, 12),
    syncStatus: SyncStatus.failed,
  ),
];

List<Override> _journeyBase({JourneyTrackingState tracker = const JourneyTrackingState()}) => [
      syncControllerProvider.overrideWith((ref) => _JourneyNoopSync(ref)),
      journeyTrackerProvider.overrideWith((ref) => _FrozenTracker(tracker)),
    ];

final _recordingJ1 = JourneyTrackingState(journeyId: 'j1', tracking: true, lastFix: _journeyRoute.last, distanceKm: 86.3, pointCount: 12);

List<Override> _list({List<Journey>? journeys, JourneyTrackingState tracker = const JourneyTrackingState()}) => [
      ..._journeyBase(tracker: tracker),
      journeyListProvider.overrideWith((ref) async => journeys ?? _journeys),
    ];

List<Override> _detail(Journey journey, {List<JourneyStop>? stops, JourneyTrackingState tracker = const JourneyTrackingState()}) => [
      ..._journeyBase(tracker: tracker),
      journeyDetailProvider(journey.id).overrideWith((ref) async => journey),
      journeyStopsProvider(journey.id).overrideWith((ref) async => stops ?? _stops),
      journeyRouteProvider(journey.id).overrideWith((ref) async => _journeyRoute),
    ];

final _ended = _journeys[1];

/// Journeys and journey detail (`journey_`).
final journeyShots = <String, ShotSpec>{
  'journey_list': ShotSpec(() => const _JourneyPushed(JourneysScreen()), overrides: _list(tracker: _recordingJ1)),
  'journey_list_dark': ShotSpec(() => const _JourneyPushed(JourneysScreen()), overrides: _list(tracker: _recordingJ1), dark: true),
  'journey_list_past_only': ShotSpec(
    () => const _JourneyPushed(JourneysScreen()),
    overrides: _list(journeys: _journeys.skip(1).toList()),
  ),
  'journey_list_empty': ShotSpec(() => const _JourneyPushed(JourneysScreen()), overrides: _list(journeys: const [])),
  'journey_form': ShotSpec(
    () => _JourneyPushed(_OpenOver((context) => showJourneyForm(context))),
    overrides: _list(tracker: _recordingJ1),
  ),
  'journey_form_dark': ShotSpec(
    () => _JourneyPushed(_OpenOver((context) => showJourneyForm(context, existing: _journeys.first))),
    overrides: _list(tracker: _recordingJ1),
    dark: true,
  ),
  'journey_prompt': ShotSpec(
    () => _JourneyPushed(_OpenOver((context) => showTextPrompt(
          context,
          title: 'Add a note',
          hint: 'What is happening?',
          multiline: true,
          requiredField: 'A note',
        ))),
    overrides: _list(tracker: _recordingJ1),
  ),
  'journey_detail': ShotSpec(
    () => const _JourneyPushed(JourneyDetailScreen(journeyId: 'j1')),
    overrides: _detail(_journeys.first, tracker: _recordingJ1),
  ),
  'journey_detail_long': ShotSpec(
    () => const _JourneyPushed(JourneyDetailScreen(journeyId: 'j1')),
    overrides: _detail(_journeys.first, tracker: _recordingJ1),
    height: 1700,
  ),
  'journey_detail_dark': ShotSpec(
    () => const _JourneyPushed(JourneyDetailScreen(journeyId: 'j1')),
    overrides: _detail(_journeys.first),
    dark: true,
    height: 1500,
  ),
  'journey_detail_ended': ShotSpec(
    () => const _JourneyPushed(JourneyDetailScreen(journeyId: 'j2')),
    overrides: _detail(_ended, stops: const []),
    height: 1100,
  ),
};
