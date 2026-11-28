import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/core/location/location_service.dart';
import 'package:yatrix/core/utils/geo.dart';
import 'package:yatrix/features/pulse/domain/activity_type.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/tracking_controller.dart';
import 'package:yatrix/features/pulse/presentation/screens/tracking_screen.dart';
import 'package:yatrix/features/pulse/services/location_source.dart';

class _Source implements LocationSource {
  LocationReadiness readiness = LocationReadiness.ready;
  final fixes = StreamController<TrackPoint>.broadcast();

  @override
  Future<LocationReadiness> ensureReady() async => readiness;
  @override
  Stream<TrackPoint> positions(ActivityType type) => fixes.stream;
  @override
  Stream<TrackPoint> journeyPositions() => fixes.stream;
  @override
  Stream<bool> serviceEnabledChanges() => const Stream.empty();
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<void> openAppSettings() async {}
}

Widget _app(_Source source) => ProviderScope(
      overrides: [
        locationSourceProvider.overrideWithValue(source),
        trackingControllerProvider.overrideWith((ref) => TrackingController(source)),
        currentLocationProvider.overrideWith(
          (ref) async => const UserLocation(point: GeoPoint(27.7, 85.3), label: 'Here', isApproximate: false),
        ),
      ],
      child: const MaterialApp(home: TrackingScreen()),
    );

void main() {
  testWidgets('before starting: activity choice and a Start button', (tester) async {
    await tester.pumpWidget(_app(_Source()));
    await tester.pump();
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Cycling'), findsOneWidget);
    expect(find.textContaining('Start running'), findsOneWidget);
    await tester.tap(find.text('Cycling'));
    await tester.pump();
    expect(find.textContaining('Start cycling'), findsOneWidget);
  });

  testWidgets('permission blocked shows a banner and does not start', (tester) async {
    final source = _Source()..readiness = LocationReadiness.permissionDeniedForever;
    await tester.pumpWidget(_app(source));
    await tester.pump();
    await tester.tap(find.textContaining('Start running'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('permission is blocked'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Pause'), findsNothing);
  });

  testWidgets('the stopwatch counts up on screen without any GPS fix', (tester) async {
    await tester.pumpWidget(_app(_Source()));
    await tester.pump();
    await tester.tap(find.textContaining('Start running'));
    await tester.pump();
    await tester.pump();
    expect(find.text('0:00'), findsOneWidget);

    // Real clock moves forward while the widget's own timer repaints.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2300)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('0:02'), findsOneWidget);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();
  });

  testWidgets('tracking shows live stats with Pause and Finish; pause becomes Resume', (tester) async {
    await tester.pumpWidget(_app(_Source()));
    await tester.pump();
    await tester.tap(find.textContaining('Start running'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Finish'), findsOneWidget);
    expect(find.text('km'), findsOneWidget);
    expect(find.text('Steps'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);

    // Stop the periodic timer so the test can end.
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();
    expect(find.text('Activity summary'), findsOneWidget);
    expect(find.text('Save activity'), findsOneWidget);
  });
}
