import '../../../core/errors/app_exception.dart';
import '../data/activity_local_datasource.dart';
import '../data/activity_remote_datasource.dart';
import '../domain/activity_record.dart';

/// What one sync pass achieved.
class SyncResult {
  final int synced;
  final int failed;

  /// True when the pass stopped because the server could not be reached.
  final bool offline;

  const SyncResult({this.synced = 0, this.failed = 0, this.offline = false});
}

/// Uploads saved activities. Local data is never deleted by syncing, an
/// activity is only marked [SyncStatus.synced] after the server has accepted
/// the activity and every one of its route points.
///
/// Safe to trigger from anywhere (app start, connectivity change, "Sync now"):
/// overlapping calls share one running pass, and every request is idempotent,
/// so retries and duplicates can't create duplicate activities or points.
class ActivitySyncService {
  final ActivityLocalDataSource _local;
  final ActivityRemoteDataSource _remote;

  ActivitySyncService(this._local, this._remote);

  Future<SyncResult>? _running;

  Future<SyncResult> syncAll() => _running ??= _run().whenComplete(() => _running = null);

  Future<SyncResult> _run() async {
    var synced = 0;
    var failed = 0;
    for (final activity in await _local.needingSync()) {
      try {
        await _syncOne(activity);
        synced++;
      } on NetworkException {
        // No point trying the rest; leave everything as it is and retry on
        // the next trigger.
        return SyncResult(synced: synced, failed: failed, offline: true);
      } on SessionExpiredException {
        return SyncResult(synced: synced, failed: failed);
      } catch (e) {
        failed++;
        final message = e is AppException ? e.message : 'Upload failed';
        final latest = await _local.get(activity.id) ?? activity;
        await _local.update(latest.copyWith(syncStatus: SyncStatus.failed, lastError: message));
      }
    }
    return SyncResult(synced: synced, failed: failed);
  }

  Future<void> _syncOne(ActivityRecord start) async {
    await _remote.upsert(start);

    var current = start;
    while (true) {
      final batch = await _local.points(
        current.id,
        fromSeq: current.pointsUploaded,
        limit: ActivityRemoteDataSource.maxPointsPerRequest,
      );
      if (batch.isEmpty) break;
      await _remote.uploadPoints(current.id, batch.first.seq, batch.map((e) => e.point).toList());
      current = current.copyWith(pointsUploaded: batch.last.seq + 1);
      // Remember progress so a failure halfway doesn't re-upload everything.
      await _local.update(current);
    }

    await _local.update(current.copyWith(syncStatus: SyncStatus.synced, clearError: true));
  }
}
