import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exception.dart';
import '../../pulse/domain/track_point.dart';
import '../domain/journey.dart';
import 'journey_local_datasource.dart';
import 'journey_remote_datasource.dart';

/// Coordinates the phone's database and the server for journeys. Everything
/// is written locally first so journeys work with no connection.
class JourneyRepository {
  final JourneyLocalDataSource local;
  final JourneyRemoteDataSource remote;
  final Uuid _uuid;

  JourneyRepository(this.local, this.remote, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  Future<Journey> create({
    required String title,
    String description = '',
    JourneyVisibility visibility = JourneyVisibility.private,
    DateTime? now,
  }) async {
    final journey = Journey(
      id: _uuid.v4(),
      title: title.trim(),
      description: description.trim(),
      startDate: now ?? DateTime.now(),
      visibility: visibility,
    );
    await local.insert(journey);
    return journey;
  }

  /// Saves edits (title, description, visibility) and queues the upload.
  Future<Journey> edit(Journey journey, {String? title, String? description, JourneyVisibility? visibility}) async {
    final updated = journey.copyWith(
      title: title?.trim(),
      description: description?.trim(),
      visibility: visibility,
      syncStatus: SyncStatus.pending,
    );
    await local.update(updated);
    return updated;
  }

  Future<Journey> end(Journey journey, {DateTime? now}) async {
    final updated = journey.copyWith(endDate: now ?? DateTime.now(), syncStatus: SyncStatus.pending);
    await local.update(updated);
    return updated;
  }

  Future<Journey> reopen(Journey journey) async {
    final updated = journey.copyWith(clearEndDate: true, syncStatus: SyncStatus.pending);
    await local.update(updated);
    return updated;
  }

  /// Stores route points and the journey's running distance.
  Future<void> recordRoute(String journeyId, List<TrackPoint> points, {required double distanceKm}) async {
    await local.appendPoints(journeyId, points);
    final journey = await local.get(journeyId);
    if (journey != null) {
      await local.update(journey.copyWith(distanceKm: distanceKm, syncStatus: journey.syncStatus == SyncStatus.synced ? SyncStatus.pending : null));
    }
  }

  Future<JourneyStop> addStop({
    required String journeyId,
    required StopKind kind,
    String? title,
    String? text,
    String? photoPath,
    String? placeName,
    double? lat,
    double? lng,
    DateTime? recordedAt,
  }) async {
    final stop = JourneyStop(
      id: _uuid.v4(),
      journeyId: journeyId,
      kind: kind,
      title: _blankToNull(title),
      text: _blankToNull(text),
      photoPath: photoPath,
      placeName: _blankToNull(placeName),
      lat: lat,
      lng: lng,
      recordedAt: recordedAt ?? DateTime.now(),
    );
    await local.upsertStop(stop);
    return stop;
  }

  /// Edits a stop's text/title and queues it for upload again.
  Future<void> editStop(JourneyStop stop, {String? title, String? text, String? placeName}) =>
      local.upsertStop(stop.copyWith(title: title, text: text, placeName: placeName, syncStatus: SyncStatus.pending));

  /// Removes a stop. If the server already has it, the server copy goes
  /// first (offline that raises [NetworkException] and nothing changes).
  Future<void> deleteStop(JourneyStop stop) async {
    if (stop.syncStatus == SyncStatus.synced) {
      try {
        await remote.deleteStop(stop.journeyId, stop.id);
      } on NotFoundException {
        // Already gone on the server.
      }
    }
    await local.deleteStop(stop.id);
  }

  /// Deletes a journey. One the server knows about is removed there first,
  /// otherwise the next pull would bring it back.
  Future<void> delete(Journey journey) async {
    if (journey.syncStatus == SyncStatus.synced || journey.pointsUploaded > 0) {
      try {
        await remote.delete(journey.id);
      } on NotFoundException {
        // Already gone on the server.
      }
    }
    await local.delete(journey.id);
  }

  Future<List<Journey>> list() => local.list();
  Future<Journey?> get(String id) => local.get(id);
  Future<Journey?> open() => local.open();
  Future<List<JourneyStop>> stops(String journeyId) => local.stops(journeyId);

  /// The route: stored on the phone when recorded here, otherwise downloaded
  /// once and cached. Stops pulled from the server are cached the same way.
  Future<List<TrackPoint>> route(Journey journey) async {
    if (journey.hasLocalPoints) {
      return (await local.points(journey.id)).map((e) => e.point).toList();
    }
    final points = await remote.points(journey.id);
    await local.replacePoints(journey.id, points);
    final refreshed = await local.get(journey.id);
    if (refreshed != null) {
      await local.update(refreshed.copyWith(pointsUploaded: points.length, hasLocalPoints: true));
    }
    return points;
  }

  /// Adds journeys that exist only on the server (another device, reinstall)
  /// and their stops. Existing local rows are never overwritten.
  Future<int> pullRemote() async {
    var added = 0;
    String? cursor;
    do {
      final page = await remote.list(cursor: cursor);
      for (final item in page.items) {
        if (await local.get(item.id) != null) continue;
        await local.insert(item);
        final detail = await remote.detail(item.id);
        for (final stop in detail.stops) {
          await local.upsertStop(stop);
        }
        added++;
      }
      cursor = page.nextCursor;
    } while (cursor != null);
    return added;
  }

  static String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
