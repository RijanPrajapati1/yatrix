import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatrix/core/network/api_client.dart';
import 'package:yatrix/core/storage/app_database_schema.dart';
import 'package:yatrix/features/journeys/data/journey_local_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_remote_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_repository.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_tracker.dart';
import 'package:yatrix/features/pulse/domain/activity_type.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/tracking_controller.dart' show TrackingIssue;
import 'package:yatrix/features/pulse/services/location_source.dart';

class _Source implements LocationSource {
  LocationReadiness readiness = LocationReadiness.ready;
  bool throwOnStream = false;
  var fixes = StreamController<TrackPoint>.broadcast();
  int streamsOpened = 0;

  @override
  Future<LocationReadiness> ensureReady() async => readiness;
  @override
  Stream<TrackPoint> positions(ActivityType type) => fixes.stream;
  @override
  Stream<TrackPoint> journeyPositions() {
    if (throwOnStream) throw UnsupportedError('no plugin');
    streamsOpened++;
    return fixes.stream;
  }

  @override
  Stream<bool> serviceEnabledChanges() => const Stream.empty();
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<void> openAppSettings() async {}
}

// ~111 m per 0.001 deg of latitude.
TrackPoint fix(int minutes, double lat, {double acc = 20}) => TrackPoint(
      latitude: lat,
      longitude: 85.3,
      accuracy: acc,
      timestamp: DateTime.utc(2026, 1, 1).add(Duration(minutes: minutes)),
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late _Source source;
  late JourneyRepository repo;
  late JourneyLocalDataSource local;
  late JourneyTracker tracker;
  late String journeyId;

  setUp(() async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: AppDatabaseSchema.version,
        onConfigure: AppDatabaseSchema.onConfigure,
        onCreate: AppDatabaseSchema.onCreate,
      ),
    );
    addTearDown(db.close);
    local = JourneyLocalDataSource(db, 'u1');
    repo = JourneyRepository(local, JourneyRemoteDataSource(ApiClient(Dio())));
    source = _Source();
    tracker = JourneyTracker(source, () async => repo);
    addTearDown(tracker.dispose);
    journeyId = (await repo.create(title: 'Trip')).id;
  });

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

  test('records points, ignores standing still and bad accuracy', () async {
    expect(await tracker.start(journeyId), isTrue);
    source.fixes.add(fix(0, 27.000)); // first point
    source.fixes.add(fix(1, 27.0001)); // ~11 m: below the 30 m floor
    source.fixes.add(fix(2, 27.002, acc: 500)); // too inaccurate
    source.fixes.add(fix(3, 27.001)); // ~111 m: accepted
    source.fixes.add(fix(4, 27.002)); // ~111 m: accepted
    await settle();
    await tracker.stop();

    final points = await local.points(journeyId);
    expect(points, hasLength(3));
    expect(tracker.state.distanceKm, closeTo(0.222, 0.01));
    expect((await repo.get(journeyId))!.distanceKm, closeTo(0.222, 0.01));
  });

  test('tells the rider when fixes are too weak to use, and clears it on a good one', () async {
    await tracker.start(journeyId);
    source.fixes.add(fix(0, 27.0, acc: 900)); // network-grade fix: not usable
    await settle();
    expect(tracker.state.issue, TrackingIssue.signalLost);
    expect(tracker.state.pointCount, 0);

    source.fixes.add(fix(1, 27.0, acc: 15));
    await settle();
    expect(tracker.state.issue, TrackingIssue.none);
    expect(tracker.state.lastFix, isNotNull);
    expect(tracker.state.pointCount, 1);
    await tracker.stop();
  });

  test('allows flight-speed jumps but rejects impossible ones', () async {
    await tracker.start(journeyId);
    source.fixes.add(fix(0, 27.0));
    // ~900 km in 60 min = 250 m/s: a flight, accepted.
    source.fixes.add(fix(60, 35.0));
    // ~900 km in 1 minute: not physically possible, rejected.
    source.fixes.add(fix(61, 43.0));
    await settle();
    await tracker.stop();
    expect(await local.points(journeyId), hasLength(2));
  });

  test('continues the journey total instead of restarting at zero', () async {
    await tracker.start(journeyId, startingDistanceKm: 10);
    source.fixes.add(fix(0, 27.0));
    source.fixes.add(fix(5, 27.001));
    await settle();
    await tracker.stop();
    expect(tracker.state.distanceKm, closeTo(10.111, 0.01));
  });

  test('flushes everything buffered when stopped, in order', () async {
    await tracker.start(journeyId);
    for (var i = 0; i < 12; i++) {
      source.fixes.add(fix(i, 27.0 + i * 0.001));
    }
    await settle();
    await tracker.stop();
    final seqs = (await local.points(journeyId)).map((p) => p.seq).toList();
    expect(seqs, [for (var i = 0; i < 12; i++) i]);
  });

  test('a second start while recording is ignored', () async {
    expect(await tracker.start(journeyId), isTrue);
    expect(await tracker.start(journeyId), isFalse);
    expect(source.streamsOpened, 1);
  });

  test('permission blocked: not recording, issue reported', () async {
    source.readiness = LocationReadiness.permissionDeniedForever;
    expect(await tracker.start(journeyId), isFalse);
    expect(tracker.state.tracking, isFalse);
    expect(tracker.state.issue, TrackingIssue.permissionDeniedForever);
  });

  test('a location plugin that throws leaves it cleanly stopped', () async {
    source.throwOnStream = true;
    expect(await tracker.start(journeyId), isFalse);
    expect(tracker.state.tracking, isFalse);
    expect(tracker.state.issue, TrackingIssue.unavailable);
  });

  test('can be started again after stopping', () async {
    await tracker.start(journeyId);
    await tracker.stop();
    expect(await tracker.start(journeyId), isTrue);
  });
}
