import 'package:sqflite/sqflite.dart';

import '../domain/activity_record.dart';
import '../domain/activity_type.dart';
import '../domain/track_point.dart';

/// SQLite storage for activities and their GPS points. Everything the rider
/// records lands here first, so tracking never needs a connection and nothing
/// is deleted until the server has confirmed it.
class ActivityLocalDataSource {
  final Database _db;

  /// Every query is scoped to this user, so a second account signing in on the
  /// same phone never sees or uploads the first account's activities.
  final String _userId;

  ActivityLocalDataSource(this._db, this._userId);

  static const _activities = 'activities';
  static const _points = 'activity_points';
  static const version = 1;

  /// Creates the schema. Pass to `openDatabase(onCreate: ...)`.
  static Future<void> onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_activities (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        type TEXT NOT NULL,
        status TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        start_time INTEGER NOT NULL,
        end_time INTEGER,
        duration_sec INTEGER NOT NULL DEFAULT 0,
        distance_km REAL NOT NULL DEFAULT 0,
        avg_speed_kmh REAL NOT NULL DEFAULT 0,
        max_speed_kmh REAL NOT NULL DEFAULT 0,
        avg_pace_min_km REAL,
        steps INTEGER,
        calories REAL NOT NULL DEFAULT 0,
        elevation_gain_m REAL NOT NULL DEFAULT 0,
        point_count INTEGER NOT NULL DEFAULT 0,
        points_uploaded INTEGER NOT NULL DEFAULT 0,
        has_local_points INTEGER NOT NULL DEFAULT 1,
        last_error TEXT
      )
    ''');
    await db.execute('CREATE INDEX idx_activities_start ON $_activities (start_time DESC)');
    await db.execute('''
      CREATE TABLE $_points (
        activity_id TEXT NOT NULL,
        seq INTEGER NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        alt REAL NOT NULL,
        acc REAL NOT NULL,
        spd REAL NOT NULL,
        hdg REAL NOT NULL,
        t INTEGER NOT NULL,
        PRIMARY KEY (activity_id, seq),
        FOREIGN KEY (activity_id) REFERENCES $_activities (id) ON DELETE CASCADE
      )
    ''');
  }

  static Future<void> onConfigure(Database db) => db.execute('PRAGMA foreign_keys = ON');

  Future<void> insert(ActivityRecord a) =>
      _db.insert(_activities, {..._toRow(a), 'user_id': _userId}, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Overwrites every column of an existing activity.
  Future<void> update(ActivityRecord a) =>
      _db.update(_activities, _toRow(a), where: 'id = ? AND user_id = ?', whereArgs: [a.id, _userId]);

  Future<ActivityRecord?> get(String id) async {
    final rows = await _db.query(_activities, where: 'id = ? AND user_id = ?', whereArgs: [id, _userId], limit: 1);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Newest first. Drafts (still recording / unsaved) are excluded; they are
  /// found through [unfinished].
  Future<List<ActivityRecord>> history() async {
    final rows = await _db.query(
      _activities,
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: [_userId, SyncStatus.draft.name],
      orderBy: 'start_time DESC',
    );
    return rows.map(_fromRow).toList();
  }

  /// The activity that was being recorded (or awaiting save) when the app
  /// died, if any.
  Future<ActivityRecord?> unfinished() async {
    final rows = await _db.query(
      _activities,
      where: 'user_id = ? AND sync_status = ?',
      whereArgs: [_userId, SyncStatus.draft.name],
      orderBy: 'start_time DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Activities that still need uploading, oldest first.
  Future<List<ActivityRecord>> needingSync() async {
    final rows = await _db.query(
      _activities,
      where: 'user_id = ? AND sync_status IN (?, ?)',
      whereArgs: [_userId, SyncStatus.pending.name, SyncStatus.failed.name],
      orderBy: 'start_time ASC',
    );
    return rows.map(_fromRow).toList();
  }

  /// Appends points with consecutive sequence numbers and bumps the activity's
  /// point count, atomically, so a crash can't leave them out of step.
  Future<void> appendPoints(String activityId, List<TrackPoint> points) async {
    if (points.isEmpty) return;
    await _db.transaction((txn) async {
      final rows = await txn.query(_activities, columns: ['point_count'], where: 'id = ?', whereArgs: [activityId]);
      if (rows.isEmpty) return;
      var seq = rows.first['point_count'] as int;
      final batch = txn.batch();
      for (final p in points) {
        batch.insert(
          _points,
          {
            'activity_id': activityId,
            'seq': seq++,
            'lat': p.latitude,
            'lng': p.longitude,
            'alt': p.altitude,
            'acc': p.accuracy,
            'spd': p.speed,
            'hdg': p.heading,
            't': p.timestamp.toUtc().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
      await txn.update(_activities, {'point_count': seq}, where: 'id = ?', whereArgs: [activityId]);
    });
  }

  /// Points with `seq >= fromSeq`, in order. Each map has `seq` plus the
  /// fields of [TrackPoint.toJson].
  Future<List<({int seq, TrackPoint point})>> points(String activityId, {int fromSeq = 0, int? limit}) async {
    final rows = await _db.query(
      _points,
      where: 'activity_id = ? AND seq >= ?',
      whereArgs: [activityId, fromSeq],
      orderBy: 'seq ASC',
      limit: limit,
    );
    return rows
        .map((r) => (
              seq: r['seq'] as int,
              point: TrackPoint.fromJson({
                'lat': r['lat'],
                'lng': r['lng'],
                'alt': r['alt'],
                'acc': r['acc'],
                'spd': r['spd'],
                'hdg': r['hdg'],
                't': r['t'],
              }),
            ))
        .toList();
  }

  /// Replaces the stored route (used when a route pulled from the server is
  /// cached for offline viewing).
  Future<void> replacePoints(String activityId, List<TrackPoint> points) async {
    await _db.transaction((txn) async {
      await txn.delete(_points, where: 'activity_id = ?', whereArgs: [activityId]);
    });
    await _db.update(_activities, {'point_count': 0}, where: 'id = ?', whereArgs: [activityId]);
    await appendPoints(activityId, points);
    await _db.update(_activities, {'has_local_points': 1}, where: 'id = ?', whereArgs: [activityId]);
  }

  Future<void> delete(String id) =>
      _db.delete(_activities, where: 'id = ? AND user_id = ?', whereArgs: [id, _userId]);

  Map<String, Object?> _toRow(ActivityRecord a) => {
        'id': a.id,
        'type': a.type.name,
        'status': a.status.name,
        'sync_status': a.syncStatus.name,
        'start_time': a.startTime.toUtc().millisecondsSinceEpoch,
        'end_time': a.endTime?.toUtc().millisecondsSinceEpoch,
        'duration_sec': a.durationSec,
        'distance_km': a.distanceKm,
        'avg_speed_kmh': a.averageSpeedKmh,
        'max_speed_kmh': a.maxSpeedKmh,
        'avg_pace_min_km': a.averagePaceMinKm,
        'steps': a.steps,
        'calories': a.calories,
        'elevation_gain_m': a.elevationGainM,
        'point_count': a.pointCount,
        'points_uploaded': a.pointsUploaded,
        'has_local_points': a.hasLocalPoints ? 1 : 0,
        'last_error': a.lastError,
      };

  ActivityRecord _fromRow(Map<String, Object?> r) => ActivityRecord(
        id: r['id'] as String,
        type: ActivityType.fromName(r['type'] as String?),
        status: RecordStatus.values.firstWhere((s) => s.name == r['status'], orElse: () => RecordStatus.finished),
        syncStatus: SyncStatus.values.firstWhere((s) => s.name == r['sync_status'], orElse: () => SyncStatus.pending),
        startTime: DateTime.fromMillisecondsSinceEpoch(r['start_time'] as int, isUtc: true),
        endTime: r['end_time'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['end_time'] as int, isUtc: true),
        durationSec: r['duration_sec'] as int,
        distanceKm: (r['distance_km'] as num).toDouble(),
        averageSpeedKmh: (r['avg_speed_kmh'] as num).toDouble(),
        maxSpeedKmh: (r['max_speed_kmh'] as num).toDouble(),
        averagePaceMinKm: (r['avg_pace_min_km'] as num?)?.toDouble(),
        steps: r['steps'] as int?,
        calories: (r['calories'] as num).toDouble(),
        elevationGainM: (r['elevation_gain_m'] as num).toDouble(),
        pointCount: r['point_count'] as int,
        pointsUploaded: r['points_uploaded'] as int,
        hasLocalPoints: (r['has_local_points'] as int) == 1,
        lastError: r['last_error'] as String?,
      );
}
