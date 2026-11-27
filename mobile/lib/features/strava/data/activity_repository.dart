import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exception.dart';
import '../domain/activity_record.dart';
import '../domain/activity_stats.dart';
import '../domain/activity_type.dart';
import '../domain/track_point.dart';
import 'activity_local_datasource.dart';
import 'activity_remote_datasource.dart';

/// Coordinates the phone's database and the server. The database is the
/// source of truth while recording; the server copy is filled in later by
/// the sync service.
class ActivityRepository {
  final ActivityLocalDataSource local;
  final ActivityRemoteDataSource remote;
  final Uuid _uuid;

  ActivityRepository(this.local, this.remote, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  /// Creates the draft row for a new recording. Called the moment tracking
  /// starts so a crash a second later is already recoverable.
  Future<ActivityRecord> beginRecording(ActivityType type, DateTime start) async {
    final record = ActivityRecord(id: _uuid.v4(), type: type, startTime: start);
    await local.insert(record);
    return record;
  }

  Future<void> appendPoints(String id, List<TrackPoint> points) => local.appendPoints(id, points);

  /// Persists the live numbers (and paused/recording state) so a restart can
  /// recover them.
  Future<void> checkpoint(String id, ActivityStats stats, RecordStatus status) async {
    final record = await local.get(id);
    if (record == null) return;
    await local.update(record.copyWith(stats: stats, status: status));
  }

  /// Marks the recording as finished but still a draft: the rider has not
  /// chosen to save or discard it yet, so nothing is uploaded.
  Future<void> finishRecording(String id, ActivityStats stats, DateTime end) async {
    final record = await local.get(id);
    if (record == null) return;
    await local.update(record.copyWith(stats: stats, status: RecordStatus.finished, endTime: end));
  }

  /// The rider chose Save: queue it for upload.
  Future<void> save(String id) async {
    final record = await local.get(id);
    if (record == null) return;
    await local.update(record.copyWith(syncStatus: SyncStatus.pending, clearError: true));
  }

  /// Gives up a draft. Only drafts: a saved activity is removed with [delete].
  Future<void> discardDraft(String id) async {
    final record = await local.get(id);
    if (record == null || record.syncStatus != SyncStatus.draft) return;
    await local.delete(id);
  }

  /// Turns a crashed recording into a finished draft using what was saved:
  /// the last checkpoint for the numbers, the last stored point for the end.
  Future<ActivityRecord?> finalizeRecovered(String id) async {
    final record = await local.get(id);
    if (record == null) return null;
    if (record.status == RecordStatus.finished) return record;
    final last = await local.points(id, fromSeq: record.pointCount > 0 ? record.pointCount - 1 : 0);
    final end = last.isNotEmpty ? last.last.point.timestamp : record.startTime.add(Duration(seconds: record.durationSec));
    final updated = record.copyWith(status: RecordStatus.finished, endTime: end);
    await local.update(updated);
    return updated;
  }

  Future<ActivityRecord?> unfinished() => local.unfinished();

  Future<List<ActivityRecord>> history() => local.history();

  Future<ActivityRecord?> get(String id) => local.get(id);

  /// The route: from the phone when it has it, otherwise downloaded once and
  /// cached for offline viewing.
  Future<List<TrackPoint>> route(ActivityRecord record) async {
    if (record.hasLocalPoints) {
      return (await local.points(record.id)).map((e) => e.point).toList();
    }
    final downloaded = await remote.points(record.id);
    await local.replacePoints(record.id, downloaded);
    final refreshed = await local.get(record.id);
    if (refreshed != null) {
      await local.update(refreshed.copyWith(pointsUploaded: downloaded.length, hasLocalPoints: true));
    }
    return downloaded;
  }

  /// Adds activities that exist on the server but not on this phone (recorded
  /// on another device, or after reinstalling). Existing local rows are never
  /// overwritten. Returns how many were added.
  Future<int> pullRemote() async {
    var added = 0;
    String? cursor;
    do {
      final page = await remote.list(cursor: cursor);
      for (final item in page.items) {
        if (await local.get(item.id) == null) {
          await local.insert(item);
          added++;
        }
      }
      cursor = page.nextCursor;
    } while (cursor != null);
    return added;
  }

  /// Deletes an activity. A synced one must be removed from the server first,
  /// otherwise the next pull would bring it back; offline that fails with the
  /// [NetworkException] so the rider knows it didn't happen.
  Future<void> delete(ActivityRecord record) async {
    if (record.syncStatus == SyncStatus.synced) {
      try {
        await remote.delete(record.id);
      } on NotFoundException {
        // Already gone on the server: fine, remove it here too.
      }
    }
    await local.delete(record.id);
  }
}
