import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatrix/core/errors/app_exception.dart';
import 'package:yatrix/core/network/api_client.dart';
import 'package:yatrix/features/strava/data/activity_local_datasource.dart';
import 'package:yatrix/features/strava/data/activity_remote_datasource.dart';
import 'package:yatrix/features/strava/data/activity_repository.dart';
import 'package:yatrix/features/strava/domain/activity_record.dart';
import 'package:yatrix/features/strava/domain/activity_stats.dart';
import 'package:yatrix/features/strava/domain/activity_type.dart';
import 'package:yatrix/features/strava/domain/track_point.dart';
import 'package:yatrix/features/strava/services/activity_recorder.dart';
import 'package:yatrix/features/strava/services/activity_sync_service.dart';

/// Pretends to be the server: remembers what it received so tests can check
/// idempotency, and can be told to fail.
class FakeRemote extends ActivityRemoteDataSource {
  FakeRemote() : super(ApiClient(Dio()));

  final activitiesById = <String, Map<String, Object?>>{};
  final pointsBySeq = <String, Map<int, TrackPoint>>{};
  Object? failWith;
  int upsertCalls = 0;
  int uploadCalls = 0;
  int failUploadAfter = -1; // fail the Nth upload (0-based) once, -1 = never

  @override
  Future<void> upsert(ActivityRecord activity) async {
    if (failWith != null) throw failWith!;
    upsertCalls++;
    activitiesById[activity.id] = activity.toApiJson();
  }

  @override
  Future<void> uploadPoints(String activityId, int firstSeq, List<TrackPoint> points) async {
    if (failWith != null) throw failWith!;
    if (failUploadAfter == uploadCalls) {
      failUploadAfter = -1;
      throw const NetworkException();
    }
    uploadCalls++;
    final map = pointsBySeq.putIfAbsent(activityId, () => {});
    for (var i = 0; i < points.length; i++) {
      map.putIfAbsent(firstSeq + i, () => points[i]); // server skips duplicates
    }
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw failWith!;
    activitiesById.remove(id);
  }
}

TrackPoint pt(int i) => TrackPoint(
      latitude: 27.0 + i * 0.0001,
      longitude: 85.3,
      accuracy: 5,
      timestamp: DateTime.utc(2026, 1, 1).add(Duration(seconds: i)),
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late ActivityLocalDataSource local;
  late FakeRemote remote;
  late ActivityRepository repo;
  late ActivitySyncService sync;

  setUp(() async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: ActivityLocalDataSource.onConfigure,
        onCreate: ActivityLocalDataSource.onCreate,
      ),
    );
    addTearDown(db.close);
    local = ActivityLocalDataSource(db, 'user-1');
    remote = FakeRemote();
    repo = ActivityRepository(local, remote);
    sync = ActivitySyncService(local, remote);
  });

  Future<ActivityRecord> savedActivity(int points) async {
    final rec = await repo.beginRecording(ActivityType.running, DateTime.utc(2026, 1, 1));
    await repo.appendPoints(rec.id, [for (var i = 0; i < points; i++) pt(i)]);
    await repo.finishRecording(
      rec.id,
      const ActivityStats(distanceKm: 1.2, duration: Duration(minutes: 8), steps: null),
      DateTime.utc(2026, 1, 1, 0, 8),
    );
    await repo.save(rec.id);
    return (await repo.get(rec.id))!;
  }

  group('local storage', () {
    test('points get consecutive sequence numbers across batches', () async {
      final rec = await repo.beginRecording(ActivityType.walking, DateTime.utc(2026));
      await repo.appendPoints(rec.id, [pt(0), pt(1)]);
      await repo.appendPoints(rec.id, [pt(2)]);
      final points = await local.points(rec.id);
      expect(points.map((p) => p.seq), [0, 1, 2]);
      expect((await repo.get(rec.id))!.pointCount, 3);
    });

    test('a draft is recoverable and hidden from history', () async {
      final rec = await repo.beginRecording(ActivityType.cycling, DateTime.utc(2026));
      await repo.appendPoints(rec.id, [pt(0), pt(1), pt(2)]);
      await repo.checkpoint(
          rec.id, const ActivityStats(distanceKm: 0.5, duration: Duration(minutes: 3)), RecordStatus.recording);

      expect(await repo.history(), isEmpty);
      final unfinished = await repo.unfinished();
      expect(unfinished!.id, rec.id);

      final recovered = await repo.finalizeRecovered(rec.id);
      expect(recovered!.status, RecordStatus.finished);
      expect(recovered.distanceKm, 0.5);
      expect(recovered.endTime, pt(2).timestamp); // end of last stored point
    });

    test('discarding a draft removes its points too', () async {
      final rec = await repo.beginRecording(ActivityType.walking, DateTime.utc(2026));
      await repo.appendPoints(rec.id, [pt(0)]);
      await repo.discardDraft(rec.id);
      expect(await repo.get(rec.id), isNull);
      expect(await local.points(rec.id), isEmpty);
    });

    test('discardDraft refuses a saved activity', () async {
      final saved = await savedActivity(3);
      await repo.discardDraft(saved.id);
      expect(await repo.get(saved.id), isNotNull);
    });

    test("another user's activities are invisible", () async {
      await savedActivity(2);
      final other = ActivityLocalDataSource(
          await databaseFactoryFfi.openDatabase(inMemoryDatabasePath), 'user-2');
      expect(await other.history(), isEmpty);
    });

    test('no step sensor is stored as null, not zero', () async {
      final saved = await savedActivity(2);
      expect(saved.steps, isNull);
    });
  });

  group('recorder', () {
    test('flushes in batches and on checkpoint without losing order', () async {
      final recorder = ActivityRecorder(() async => repo);
      await recorder.begin(ActivityType.running, DateTime.utc(2026));
      for (var i = 0; i < 25; i++) {
        recorder.addPoint(pt(i));
      }
      await recorder.checkpoint(const ActivityStats(distanceKm: 1), RecordStatus.recording);
      final points = await local.points(recorder.activityId!);
      expect(points.length, 25);
      expect(points.map((p) => p.seq), [for (var i = 0; i < 25; i++) i]);
    });
  });

  group('sync', () {
    test('uploads the activity and every point, then marks it synced', () async {
      final saved = await savedActivity(2500);
      final result = await sync.syncAll();
      expect(result.synced, 1);
      expect(remote.pointsBySeq[saved.id]!.length, 2500);
      final after = (await repo.get(saved.id))!;
      expect(after.syncStatus, SyncStatus.synced);
      expect(after.pointsUploaded, 2500);
    });

    test('keeps local data after syncing', () async {
      final saved = await savedActivity(10);
      await sync.syncAll();
      expect((await local.points(saved.id)).length, 10);
    });

    test('running sync twice does not duplicate anything', () async {
      final saved = await savedActivity(30);
      await sync.syncAll();
      await sync.syncAll();
      expect(remote.activitiesById.length, 1);
      expect(remote.pointsBySeq[saved.id]!.length, 30);
      expect(remote.upsertCalls, 1); // already synced, not sent again
    });

    test('overlapping triggers share one pass', () async {
      await savedActivity(5);
      final a = sync.syncAll();
      final b = sync.syncAll();
      expect(identical(a, b), isTrue);
      await Future.wait([a, b]);
      expect(remote.upsertCalls, 1);
    });

    test('offline: stays pending, nothing lost, retried later', () async {
      final saved = await savedActivity(5);
      remote.failWith = const NetworkException();
      final result = await sync.syncAll();
      expect(result.offline, isTrue);
      expect((await repo.get(saved.id))!.syncStatus, SyncStatus.pending);

      remote.failWith = null;
      expect((await sync.syncAll()).synced, 1);
    });

    test('a failure halfway resumes where it stopped', () async {
      final saved = await savedActivity(2500); // 3 batches of <=1000
      remote.failUploadAfter = 1; // second batch fails once
      expect((await sync.syncAll()).offline, isTrue);
      expect((await repo.get(saved.id))!.pointsUploaded, 1000);

      await sync.syncAll();
      expect(remote.pointsBySeq[saved.id]!.length, 2500);
      expect((await repo.get(saved.id))!.syncStatus, SyncStatus.synced);
    });

    test('a server rejection marks it failed and is retried next pass', () async {
      final saved = await savedActivity(5);
      remote.failWith = const ValidationException('Distance is too large');
      final result = await sync.syncAll();
      expect(result.failed, 1);
      final failed = (await repo.get(saved.id))!;
      expect(failed.syncStatus, SyncStatus.failed);
      expect(failed.lastError, 'Distance is too large');

      remote.failWith = null;
      expect((await sync.syncAll()).synced, 1);
    });

    test('drafts are never uploaded', () async {
      await repo.beginRecording(ActivityType.walking, DateTime.utc(2026));
      expect((await sync.syncAll()).synced, 0);
      expect(remote.upsertCalls, 0);
    });
  });

  group('delete', () {
    test('offline delete of a synced activity keeps it and reports the error', () async {
      final saved = await savedActivity(3);
      await sync.syncAll();
      final synced = (await repo.get(saved.id))!;
      remote.failWith = const NetworkException();
      await expectLater(repo.delete(synced), throwsA(isA<NetworkException>()));
      expect(await repo.get(saved.id), isNotNull);
    });

    test('unsynced activity deletes locally without the server', () async {
      final saved = await savedActivity(3);
      remote.failWith = const NetworkException();
      await repo.delete(saved);
      expect(await repo.get(saved.id), isNull);
    });
  });
}
