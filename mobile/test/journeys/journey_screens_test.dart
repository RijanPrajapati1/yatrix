import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/features/journeys/domain/journey.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_providers.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_tracker.dart';
import 'package:yatrix/features/journeys/presentation/screens/journey_detail_screen.dart';
import 'package:yatrix/features/journeys/presentation/screens/journeys_screen.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/pulse_providers.dart';
import 'package:yatrix/features/pulse/services/activity_sync_service.dart';
import 'package:yatrix/features/pulse/services/location_source.dart';

class _NoopSync extends SyncController {
  _NoopSync(super.ref);
  @override
  Future<SyncResult> sync() async => const SyncResult();
}

/// A tracker that is already recording [journeyId], with no GPS plugin needed.
class _RecordingTracker extends JourneyTracker {
  _RecordingTracker(String journeyId, {TrackPoint? lastFix})
      : super(_NoSource(), () => throw UnimplementedError()) {
    state = JourneyTrackingState(journeyId: journeyId, tracking: true, lastFix: lastFix, pointCount: lastFix == null ? 0 : 1);
  }
}

class _NoSource implements LocationSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

List<Override> _base() => [
      syncControllerProvider.overrideWith((ref) => _NoopSync(ref)),
    ];

Widget _app(Widget home, List<Override> overrides) =>
    ProviderScope(overrides: [..._base(), ...overrides], child: MaterialApp(home: home));

void main() {
  testWidgets('empty list shows the empty state', (tester) async {
    await tester.pumpWidget(_app(const JourneysScreen(), [journeyListProvider.overrideWith((ref) async => const <Journey>[])]));
    await tester.pumpAndSettle();
    expect(find.text('No journeys yet'), findsOneWidget);
    expect(find.text('New journey'), findsOneWidget);
  });

  testWidgets('a storage failure also shows the empty state, not an error', (tester) async {
    await tester.pumpWidget(_app(const JourneysScreen(), [
      journeyListProvider.overrideWith((ref) async => throw UnsupportedError('no storage')),
    ]));
    await tester.pumpAndSettle();
    expect(find.text('No journeys yet'), findsOneWidget);
    expect(find.textContaining('went wrong'), findsNothing);
  });

  testWidgets('lists journeys with days, distance, stops and privacy', (tester) async {
    final journeys = [
      Journey(
        id: 'a',
        title: 'Annapurna',
        startDate: DateTime(2026, 3, 1),
        endDate: DateTime(2026, 3, 5),
        distanceKm: 62.4,
        stopCount: 7,
        syncStatus: SyncStatus.synced,
      ),
      Journey(id: 'b', title: 'Pokhara weekend', startDate: DateTime(2026, 4, 2), stopCount: 1),
    ];
    await tester.pumpWidget(_app(const JourneysScreen(), [journeyListProvider.overrideWith((ref) async => journeys)]));
    await tester.pumpAndSettle();
    expect(find.text('Annapurna'), findsOneWidget);
    expect(find.text('5 days'), findsOneWidget);
    expect(find.text('62.4 km'), findsOneWidget);
    expect(find.text('7 stops'), findsOneWidget);
    expect(find.text('1 stop'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget); // the open one
    expect(find.text('Only me'), findsWidgets); // private by default
  });

  group('journey detail', () {
    final journey = Journey(id: 'j1', title: 'Trek', startDate: DateTime(2026, 3, 1, 9), distanceKm: 4.2);
    final stops = [
      JourneyStop(id: 's1', journeyId: 'j1', kind: StopKind.note, text: 'Left at dawn', recordedAt: DateTime(2026, 3, 1, 6)),
      JourneyStop(
        id: 's2',
        journeyId: 'j1',
        kind: StopKind.place,
        placeName: 'Chame',
        lat: 28.2,
        lng: 84.2,
        recordedAt: DateTime(2026, 3, 2, 12),
        syncStatus: SyncStatus.synced,
      ),
    ];

    List<Override> detail({List<JourneyStop>? s}) => [
          journeyDetailProvider('j1').overrideWith((ref) async => journey),
          journeyStopsProvider('j1').overrideWith((ref) async => s ?? stops),
          journeyRouteProvider('j1').overrideWith((ref) async => [
                TrackPoint(latitude: 28.0, longitude: 84.0, timestamp: DateTime.utc(2026, 3, 1)),
                TrackPoint(latitude: 28.2, longitude: 84.2, timestamp: DateTime.utc(2026, 3, 2)),
              ]),
        ];

    testWidgets('shows a day-by-day timeline and the actions for an open journey', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const JourneyDetailScreen(journeyId: 'j1'), detail()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Day 1'), findsWidgets);
      expect(find.textContaining('Day 2'), findsWidgets);
      expect(find.text('Left at dawn'), findsOneWidget);
      expect(find.text('Chame'), findsOneWidget);
      expect(find.text('Record route'), findsOneWidget);
      expect(find.text('Note'), findsWidgets); // button and the note card's label
      expect(find.text('Photo'), findsOneWidget);
      expect(find.text('Place'), findsWidgets);
      expect(find.text('End journey'), findsOneWidget);
    });

    testWidgets('while recording, shows where you are on the map and follows it', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final here = TrackPoint(latitude: 28.0, longitude: 84.0, timestamp: DateTime.utc(2026, 3, 3));
      await tester.pumpWidget(_app(const JourneyDetailScreen(journeyId: 'j1'), [
        ...detail(),
        journeyTrackerProvider.overrideWith((ref) => _RecordingTracker('j1', lastFix: here)),
      ]));
      await tester.pumpAndSettle();

      final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
      expect(markers.map((m) => m.point.latitude), contains(28.0));
      // Recording is a switch that is on; turning it off pauses recording.
      expect(find.text('Record route'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(find.text('Recording in the background with low battery use.'), findsOneWidget);
      expect(find.byTooltip('My location'), findsOneWidget);
    });

    testWidgets('while waiting for the first GPS fix, says so instead of looking idle', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const JourneyDetailScreen(journeyId: 'j1'), [
        ...detail(),
        journeyTrackerProvider.overrideWith((ref) => _RecordingTracker('j1')),
      ]));
      await tester.pumpAndSettle();
      expect(find.textContaining('Getting your location'), findsOneWidget);
    });

    testWidgets('the map is not rebuilt (and re-framed) every time the route changes', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const JourneyDetailScreen(journeyId: 'j1'), detail()));
      await tester.pumpAndSettle();
      final before = tester.state(find.byType(FlutterMap));
      final container = ProviderScope.containerOf(tester.element(find.byType(JourneyDetailScreen)));
      container.invalidate(journeyRouteProvider('j1'));
      await tester.pumpAndSettle();
      expect(identical(tester.state(find.byType(FlutterMap)), before), isTrue);
    });

    testWidgets('a journey with no stops invites the first one', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const JourneyDetailScreen(journeyId: 'j1'), detail(s: const [])));
      await tester.pumpAndSettle();
      expect(find.text('Add notes, photos and places as you go.'), findsOneWidget);
    });
  });

  test('sampleRoute keeps shape, endpoints and respects the cap', () {
    final pts = [for (var i = 0; i < 10000; i++) TrackPoint(latitude: i.toDouble(), longitude: 0, timestamp: DateTime.utc(2026))];
    final sampled = sampleRoute(pts, max: 500);
    expect(sampled.length, 500);
    expect(sampled.first, pts.first);
    expect(sampled.last, pts.last);
    expect(sampleRoute(pts.take(10).toList(), max: 500), hasLength(10));
  });
}
