import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatrix/core/errors/app_exception.dart';
import 'package:yatrix/core/network/api_client.dart';
import 'package:yatrix/core/storage/app_database_schema.dart';
import 'package:yatrix/features/journeys/data/journey_local_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_remote_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_repository.dart';
import 'package:yatrix/features/journeys/domain/journey.dart';
import 'package:yatrix/features/journeys/services/journey_sync_service.dart';
import 'package:yatrix/features/pulse/data/activity_local_datasource.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';

class FakeRemote extends JourneyRemoteDataSource {
  FakeRemote() : super(ApiClient(Dio()));

  final journeysById = <String, Journey>{};
  final pointsBySeq = <String, Map<int, TrackPoint>>{};
  final stopsById = <String, JourneyStop>{};
  Object? failWith;
  int upsertCalls = 0;

  @override
  Future<void> upsert(Journey journey) async {
    if (failWith != null) throw failWith!;
    upsertCalls++;
    journeysById[journey.id] = journey;
  }

  @override
  Future<void> uploadPoints(String journeyId, int firstSeq, List<TrackPoint> points) async {
    if (failWith != null) throw failWith!;
    final map = pointsBySeq.putIfAbsent(journeyId, () => {});
    for (var i = 0; i < points.length; i++) {
      map.putIfAbsent(firstSeq + i, () => points[i]);
    }
  }

  @override
  Future<void> upsertStop(String journeyId, JourneyStop stop) async {
    if (failWith != null) throw failWith!;
    if (stop.kind == StopKind.photo && stop.photoUrl == null) {
      throw const ValidationException('photoUrl required');
    }
    stopsById[stop.id] = stop;
  }

  @override
  Future<void> deleteStop(String journeyId, String stopId) async {
    if (failWith != null) throw failWith!;
    stopsById.remove(stopId);
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw failWith!;
    journeysById.remove(id);
  }
}

TrackPoint pt(int i) => TrackPoint(
      latitude: 27.0 + i * 0.001,
      longitude: 85.3,
      accuracy: 10,
      timestamp: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late JourneyLocalDataSource local;
  late FakeRemote remote;
  late JourneyRepository repo;
  late JourneySyncService sync;
  final uploaded = <String>[];

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: AppDatabaseSchema.version,
        onConfigure: AppDatabaseSchema.onConfigure,
        onCreate: AppDatabaseSchema.onCreate,
        onUpgrade: AppDatabaseSchema.onUpgrade,
      ),
    );
    addTearDown(db.close);
    uploaded.clear();
    local = JourneyLocalDataSource(db, 'user-1');
    remote = FakeRemote();
    repo = JourneyRepository(local, remote);
    sync = JourneySyncService(local, remote, (path) async {
      uploaded.add(path);
      return 'https://cdn.test/${path.split('/').last}';
    });
  });

  group('database upgrade', () {
    test('v1 -> v2 keeps Pulse activities and adds the journey tables', () async {
      final path = '${Directory.systemTemp.path}/yatrix_upgrade_${DateTime.now().microsecondsSinceEpoch}.db';
      final v1 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: ActivityLocalDataSource.onConfigure,
          onCreate: ActivityLocalDataSource.onCreate,
        ),
      );
      await v1.insert('activities', {
        'id': 'a1',
        'user_id': 'user-1',
        'type': 'running',
        'status': 'finished',
        'sync_status': 'synced',
        'start_time': 1,
      });
      await v1.close();

      final v2 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: AppDatabaseSchema.version,
          onConfigure: AppDatabaseSchema.onConfigure,
          onCreate: AppDatabaseSchema.onCreate,
          onUpgrade: AppDatabaseSchema.onUpgrade,
        ),
      );
      addTearDown(v2.close);
      expect(await v2.query('activities'), hasLength(1));
      expect(await JourneyLocalDataSource(v2, 'user-1').list(), isEmpty);
    });
  });

  group('storage', () {
    test('creating a journey makes it the open one, ending it closes it', () async {
      final j = await repo.create(title: '  Annapurna  ');
      expect(j.title, 'Annapurna');
      expect(j.visibility, JourneyVisibility.private); // private by default
      expect((await repo.open())!.id, j.id);
      await repo.end(j);
      expect(await repo.open(), isNull);
    });

    test('route points keep order across batches and update distance', () async {
      final j = await repo.create(title: 'T');
      await repo.recordRoute(j.id, [pt(0), pt(1)], distanceKm: 0.1);
      await repo.recordRoute(j.id, [pt(2)], distanceKm: 0.2);
      final points = await local.points(j.id);
      expect(points.map((p) => p.seq), [0, 1, 2]);
      final reloaded = (await repo.get(j.id))!;
      expect(reloaded.pointCount, 3);
      expect(reloaded.distanceKm, 0.2);
    });

    test('stops are stored in time order and counted', () async {
      final j = await repo.create(title: 'T');
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'Later', recordedAt: DateTime.utc(2026, 1, 2));
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'Earlier', recordedAt: DateTime.utc(2026, 1, 1));
      final stops = await repo.stops(j.id);
      expect(stops.map((s) => s.text), ['Earlier', 'Later']);
      expect((await repo.get(j.id))!.stopCount, 2);
    });

    test('blank text is stored as null, not an empty string', () async {
      final j = await repo.create(title: 'T');
      final s = await repo.addStop(journeyId: j.id, kind: StopKind.place, placeName: '   ', lat: 27, lng: 85);
      expect(s.placeName, isNull);
      expect(s.hasLocation, isTrue);
    });

    test("another user's journeys are invisible", () async {
      await repo.create(title: 'Mine');
      final other = JourneyLocalDataSource(db, 'user-2');
      expect(await other.list(), isEmpty);
    });

    test('deleting a journey removes its points and stops', () async {
      final j = await repo.create(title: 'T');
      await repo.recordRoute(j.id, [pt(0)], distanceKm: 0);
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'x');
      await repo.delete(j);
      expect(await repo.get(j.id), isNull);
      expect(await local.points(j.id), isEmpty);
    });

    test('API bodies send explicit nulls so reopening/clearing reaches the server', () {
      final open = Journey(id: 'x', title: 't', startDate: DateTime.utc(2026));
      expect(open.toApiJson().containsKey('endDate'), isTrue);
      expect(open.toApiJson()['endDate'], isNull);
      final stop = JourneyStop(id: 's', journeyId: 'x', kind: StopKind.note, text: 'hi', recordedAt: DateTime.utc(2026));
      final body = stop.toApiJson();
      expect(body['text'], 'hi');
      expect(body.containsKey('photoUrl') && body['photoUrl'] == null, isTrue);
      expect(body['lat'], isNull);
    });

    test('dayCount counts the first day as day 1', () {
      final j = Journey(id: 'x', title: 't', startDate: DateTime(2026, 3, 1, 22), endDate: DateTime(2026, 3, 4, 8));
      expect(j.dayCount(), 4);
      expect(Journey(id: 'x', title: 't', startDate: DateTime(2026, 3, 1), endDate: DateTime(2026, 3, 1, 23)).dayCount(), 1);
    });
  });

  group('sync', () {
    test('uploads journey, route and stops; photos are uploaded first', () async {
      final j = await repo.create(title: 'Trip');
      await repo.recordRoute(j.id, [for (var i = 0; i < 2500; i++) pt(i)], distanceKm: 12);
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'Hello');
      await repo.addStop(journeyId: j.id, kind: StopKind.photo, photoPath: '/data/p1.jpg');

      final result = await sync.syncAll();
      expect(result.synced, 1);
      expect(remote.pointsBySeq[j.id]!.length, 2500);
      expect(remote.stopsById.length, 2);
      expect(uploaded, ['/data/p1.jpg']);
      expect(remote.stopsById.values.firstWhere((s) => s.kind == StopKind.photo).photoUrl, 'https://cdn.test/p1.jpg');
      expect((await repo.get(j.id))!.syncStatus, SyncStatus.synced);
      expect((await repo.stops(j.id)).every((s) => s.syncStatus == SyncStatus.synced), isTrue);
    });

    test('a second pass sends nothing new', () async {
      final j = await repo.create(title: 'Trip');
      await repo.addStop(journeyId: j.id, kind: StopKind.photo, photoPath: '/data/p1.jpg');
      await sync.syncAll();
      await sync.syncAll();
      expect(remote.upsertCalls, 1);
      expect(uploaded, hasLength(1));
    });

    test('a stop added later to a synced journey is uploaded on the next pass', () async {
      final j = await repo.create(title: 'Trip');
      await sync.syncAll();
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'New');
      expect((await sync.syncAll()).synced, 1);
      expect(remote.stopsById, hasLength(1));
    });

    test('new route points after a sync make the journey pending again', () async {
      final j = await repo.create(title: 'Trip');
      await sync.syncAll();
      await repo.recordRoute(j.id, [pt(0)], distanceKm: 1);
      expect((await repo.get(j.id))!.syncStatus, SyncStatus.pending);
      await sync.syncAll();
      expect(remote.pointsBySeq[j.id]!.length, 1);
    });

    test('offline leaves everything pending for the next pass', () async {
      final j = await repo.create(title: 'Trip');
      remote.failWith = const NetworkException();
      expect((await sync.syncAll()).offline, isTrue);
      expect((await repo.get(j.id))!.syncStatus, SyncStatus.pending);
      remote.failWith = null;
      expect((await sync.syncAll()).synced, 1);
    });

    test('a photo that fails to upload is retried without losing the rest', () async {
      final j = await repo.create(title: 'Trip');
      await repo.addStop(journeyId: j.id, kind: StopKind.note, text: 'fine');
      await repo.addStop(journeyId: j.id, kind: StopKind.photo, photoPath: '/data/bad.jpg');
      var fail = true;
      final flaky = JourneySyncService(local, remote, (path) async {
        if (fail) throw const ServerException('storage down');
        return 'https://cdn.test/ok.jpg';
      });

      final first = await flaky.syncAll();
      expect(first.failed, 1);
      final stops = await repo.stops(j.id);
      expect(stops.firstWhere((s) => s.kind == StopKind.note).syncStatus, SyncStatus.synced);
      expect(stops.firstWhere((s) => s.kind == StopKind.photo).syncStatus, SyncStatus.failed);
      expect((await repo.get(j.id))!.syncStatus, SyncStatus.failed);

      fail = false;
      expect((await flaky.syncAll()).synced, 1);
      expect((await repo.get(j.id))!.syncStatus, SyncStatus.synced);
    });

    test('overlapping triggers share one pass', () async {
      await repo.create(title: 'Trip');
      final a = sync.syncAll();
      final b = sync.syncAll();
      expect(identical(a, b), isTrue);
      await Future.wait([a, b]);
      expect(remote.upsertCalls, 1);
    });

    test('offline delete of a synced journey keeps it and reports the error', () async {
      final j = await repo.create(title: 'Trip');
      await sync.syncAll();
      final synced = (await repo.get(j.id))!;
      remote.failWith = const NetworkException();
      await expectLater(repo.delete(synced), throwsA(isA<NetworkException>()));
      expect(await repo.get(j.id), isNotNull);
    });

    test('a never-synced journey deletes locally even offline', () async {
      final j = await repo.create(title: 'Trip');
      remote.failWith = const NetworkException();
      await repo.delete(j);
      expect(await repo.get(j.id), isNull);
    });
  });
}
