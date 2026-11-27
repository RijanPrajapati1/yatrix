import '../../../core/errors/app_exception.dart';
import '../data/journey_local_datasource.dart';
import '../data/journey_remote_datasource.dart';
import '../domain/journey.dart';

class JourneySyncResult {
  final int synced;
  final int failed;
  final bool offline;
  const JourneySyncResult({this.synced = 0, this.failed = 0, this.offline = false});
}

/// Uploads a photo file from the phone and returns its public URL.
typedef PhotoUploader = Future<String> Function(String localPath);

/// Uploads journeys: the journey, its route in batches, then its stops
/// (uploading each photo first). Nothing local is deleted. A journey is only
/// marked synced once the server accepted everything; every request is
/// idempotent, so retrying never duplicates anything.
class JourneySyncService {
  final JourneyLocalDataSource _local;
  final JourneyRemoteDataSource _remote;
  final PhotoUploader _uploadPhoto;

  JourneySyncService(this._local, this._remote, this._uploadPhoto);

  Future<JourneySyncResult>? _running;

  Future<JourneySyncResult> syncAll() => _running ??= _run().whenComplete(() => _running = null);

  Future<JourneySyncResult> _run() async {
    var synced = 0;
    var failed = 0;
    for (final journey in await _local.needingSync()) {
      try {
        final ok = await _syncOne(journey);
        ok ? synced++ : failed++;
      } on NetworkException {
        return JourneySyncResult(synced: synced, failed: failed, offline: true);
      } on SessionExpiredException {
        return JourneySyncResult(synced: synced, failed: failed);
      } catch (e) {
        failed++;
        final latest = await _local.get(journey.id) ?? journey;
        await _local.update(latest.copyWith(
          syncStatus: SyncStatus.failed,
          lastError: e is AppException ? e.message : 'Upload failed',
        ));
      }
    }
    return JourneySyncResult(synced: synced, failed: failed);
  }

  /// Returns false if the journey uploaded but a stop was rejected.
  Future<bool> _syncOne(Journey start) async {
    // Re-read so edits made while an earlier journey was uploading are kept.
    var current = await _local.get(start.id) ?? start;
    final baseline = current; // what is being uploaded
    await _remote.upsert(current);

    while (true) {
      final batch = await _local.points(
        current.id,
        fromSeq: current.pointsUploaded,
        limit: JourneyRemoteDataSource.maxPointsPerRequest,
      );
      if (batch.isEmpty) break;
      await _remote.uploadPoints(current.id, batch.first.seq, batch.map((e) => e.point).toList());
      current = current.copyWith(pointsUploaded: batch.last.seq + 1);
      await _local.update(current);
    }

    var allStopsOk = true;
    for (var stop in await _local.stopsNeedingSync(current.id)) {
      try {
        if (stop.kind == StopKind.photo && stop.photoUrl == null) {
          final path = stop.photoPath;
          if (path == null) throw const ValidationException('Photo file is missing');
          stop = stop.copyWith(photoUrl: await _uploadPhoto(path));
          await _local.upsertStop(stop); // keep the URL so a retry doesn't re-upload
        }
        await _remote.upsertStop(current.id, stop);
        await _local.upsertStop(stop.copyWith(syncStatus: SyncStatus.synced, clearError: true));
      } on NetworkException {
        rethrow;
      } on SessionExpiredException {
        rethrow;
      } catch (e) {
        allStopsOk = false;
        await _local.upsertStop(stop.copyWith(
          syncStatus: SyncStatus.failed,
          lastError: e is AppException ? e.message : 'Upload failed',
        ));
      }
    }

    // Re-read: the journey may have changed again while uploading (edited, or
    // the tracker added route points). If so it stays pending for the next pass.
    final latest = await _local.get(current.id) ?? current;
    final changedMeanwhile = latest.title != baseline.title ||
        latest.description != baseline.description ||
        latest.visibility != baseline.visibility ||
        latest.endDate != baseline.endDate ||
        latest.distanceKm != baseline.distanceKm ||
        latest.pointCount != current.pointsUploaded;
    final fullySynced = allStopsOk && !changedMeanwhile;
    await _local.update(latest.copyWith(
      pointsUploaded: current.pointsUploaded,
      syncStatus: fullySynced ? SyncStatus.synced : (allStopsOk ? SyncStatus.pending : SyncStatus.failed),
      lastError: allStopsOk ? null : 'Some stops could not be uploaded',
      clearError: allStopsOk,
    ));
    return allStopsOk;
  }
}
