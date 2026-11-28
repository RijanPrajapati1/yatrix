import 'package:sqflite/sqflite.dart';

import '../../pulse/domain/track_point.dart';
import '../domain/journey.dart';

/// SQLite storage for journeys, their route and their stops. Scoped to one
/// signed-in user so accounts never see each other's trips on a shared phone.
class JourneyLocalDataSource {
  final Database _db;
  final String _userId;

  JourneyLocalDataSource(this._db, this._userId);

  static const _journeys = 'journeys';
  static const _points = 'journey_points';
  static const _stops = 'journey_stops';

  /// Creates the journey tables (database version 2).
  static Future<void> createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_journeys (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        start_date INTEGER NOT NULL,
        end_date INTEGER,
        visibility TEXT NOT NULL DEFAULT 'private',
        distance_km REAL NOT NULL DEFAULT 0,
        point_count INTEGER NOT NULL DEFAULT 0,
        points_uploaded INTEGER NOT NULL DEFAULT 0,
        cover_url TEXT,
        sync_status TEXT NOT NULL,
        last_error TEXT,
        has_local_points INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_journeys_start ON $_journeys (start_date DESC)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_points (
        journey_id TEXT NOT NULL,
        seq INTEGER NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        alt REAL NOT NULL,
        acc REAL NOT NULL,
        spd REAL NOT NULL,
        hdg REAL NOT NULL,
        t INTEGER NOT NULL,
        PRIMARY KEY (journey_id, seq),
        FOREIGN KEY (journey_id) REFERENCES $_journeys (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_stops (
        id TEXT PRIMARY KEY,
        journey_id TEXT NOT NULL,
        kind TEXT NOT NULL,
        title TEXT,
        text TEXT,
        photo_path TEXT,
        photo_url TEXT,
        place_name TEXT,
        lat REAL,
        lng REAL,
        recorded_at INTEGER NOT NULL,
        sync_status TEXT NOT NULL,
        last_error TEXT,
        FOREIGN KEY (journey_id) REFERENCES $_journeys (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_stops_journey ON $_stops (journey_id, recorded_at)');
  }

  // ---- journeys -----------------------------------------------------------

  Future<void> insert(Journey j) =>
      _db.insert(_journeys, {..._journeyRow(j), 'user_id': _userId}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> update(Journey j) =>
      _db.update(_journeys, _journeyRow(j), where: 'id = ? AND user_id = ?', whereArgs: [j.id, _userId]);

  Future<Journey?> get(String id) async {
    final rows = await _db.query(_journeys, where: 'id = ? AND user_id = ?', whereArgs: [id, _userId], limit: 1);
    return rows.isEmpty ? null : await _withStopCount(rows.first);
  }

  /// Newest first.
  Future<List<Journey>> list() async {
    final rows = await _db.query(_journeys, where: 'user_id = ?', whereArgs: [_userId], orderBy: 'start_date DESC');
    return [for (final r in rows) await _withStopCount(r)];
  }

  /// The journey still open (no end date), if any.
  Future<Journey?> open() async {
    final rows = await _db.query(
      _journeys,
      where: 'user_id = ? AND end_date IS NULL',
      whereArgs: [_userId],
      orderBy: 'start_date DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : await _withStopCount(rows.first);
  }

  /// Journeys that have something left to upload: the journey itself is
  /// pending/failed, or one of its stops is.
  Future<List<Journey>> needingSync() async {
    final rows = await _db.rawQuery('''
      SELECT j.* FROM $_journeys j
      WHERE j.user_id = ?
        AND (j.sync_status IN ('pending', 'failed')
             OR EXISTS (SELECT 1 FROM $_stops s WHERE s.journey_id = j.id AND s.sync_status IN ('pending', 'failed')))
      ORDER BY j.start_date ASC
    ''', [_userId]);
    return [for (final r in rows) await _withStopCount(r)];
  }

  Future<void> delete(String id) => _db.delete(_journeys, where: 'id = ? AND user_id = ?', whereArgs: [id, _userId]);

  // ---- route --------------------------------------------------------------

  Future<void> appendPoints(String journeyId, List<TrackPoint> points) async {
    if (points.isEmpty) return;
    await _db.transaction((txn) async {
      final rows = await txn.query(_journeys, columns: ['point_count'], where: 'id = ?', whereArgs: [journeyId]);
      if (rows.isEmpty) return;
      var seq = rows.first['point_count'] as int;
      final batch = txn.batch();
      for (final p in points) {
        batch.insert(
          _points,
          {
            'journey_id': journeyId,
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
      // New route data means the server copy is out of date.
      await txn.rawUpdate(
        "UPDATE $_journeys SET point_count = ?, sync_status = CASE WHEN sync_status = 'synced' THEN 'pending' ELSE sync_status END WHERE id = ?",
        [seq, journeyId],
      );
    });
  }

  Future<List<({int seq, TrackPoint point})>> points(String journeyId, {int fromSeq = 0, int? limit}) async {
    final rows = await _db.query(
      _points,
      where: 'journey_id = ? AND seq >= ?',
      whereArgs: [journeyId, fromSeq],
      orderBy: 'seq ASC',
      limit: limit,
    );
    return [
      for (final r in rows)
        (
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
        ),
    ];
  }

  Future<void> replacePoints(String journeyId, List<TrackPoint> points) async {
    await _db.delete(_points, where: 'journey_id = ?', whereArgs: [journeyId]);
    await _db.update(_journeys, {'point_count': 0}, where: 'id = ?', whereArgs: [journeyId]);
    await appendPoints(journeyId, points);
    await _db.update(_journeys, {'has_local_points': 1}, where: 'id = ?', whereArgs: [journeyId]);
  }

  // ---- stops --------------------------------------------------------------

  /// Inserts or replaces a stop, and marks the journey as needing a sync.
  Future<void> upsertStop(JourneyStop s) async {
    await _db.insert(_stops, _stopRow(s), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<JourneyStop>> stops(String journeyId) async {
    final rows = await _db.query(_stops, where: 'journey_id = ?', whereArgs: [journeyId], orderBy: 'recorded_at ASC, id ASC');
    return rows.map(_stopFromRow).toList();
  }

  Future<List<JourneyStop>> stopsNeedingSync(String journeyId) async {
    final rows = await _db.query(
      _stops,
      where: "journey_id = ? AND sync_status IN ('pending', 'failed')",
      whereArgs: [journeyId],
      orderBy: 'recorded_at ASC, id ASC',
    );
    return rows.map(_stopFromRow).toList();
  }

  Future<JourneyStop?> stop(String id) async {
    final rows = await _db.query(_stops, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _stopFromRow(rows.first);
  }

  Future<void> deleteStop(String id) => _db.delete(_stops, where: 'id = ?', whereArgs: [id]);

  // ---- mapping ------------------------------------------------------------

  Future<Journey> _withStopCount(Map<String, Object?> row) async {
    final count = Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM $_stops WHERE journey_id = ?', [row['id']]),
        ) ??
        0;
    return _journeyFrom(row).copyWith(stopCount: count);
  }

  Map<String, Object?> _journeyRow(Journey j) => {
        'id': j.id,
        'title': j.title,
        'description': j.description,
        'start_date': j.startDate.toUtc().millisecondsSinceEpoch,
        'end_date': j.endDate?.toUtc().millisecondsSinceEpoch,
        'visibility': j.visibility.name,
        'distance_km': j.distanceKm,
        'point_count': j.pointCount,
        'points_uploaded': j.pointsUploaded,
        'cover_url': j.coverUrl,
        'sync_status': j.syncStatus.name,
        'last_error': j.lastError,
        'has_local_points': j.hasLocalPoints ? 1 : 0,
      };

  Journey _journeyFrom(Map<String, Object?> r) => Journey(
        id: r['id'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        startDate: DateTime.fromMillisecondsSinceEpoch(r['start_date'] as int, isUtc: true),
        endDate: r['end_date'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['end_date'] as int, isUtc: true),
        visibility: JourneyVisibility.fromName(r['visibility'] as String?),
        distanceKm: (r['distance_km'] as num).toDouble(),
        pointCount: r['point_count'] as int,
        pointsUploaded: r['points_uploaded'] as int,
        coverUrl: r['cover_url'] as String?,
        syncStatus: SyncStatus.values.firstWhere((s) => s.name == r['sync_status'], orElse: () => SyncStatus.pending),
        lastError: r['last_error'] as String?,
        hasLocalPoints: (r['has_local_points'] as int) == 1,
      );

  Map<String, Object?> _stopRow(JourneyStop s) => {
        'id': s.id,
        'journey_id': s.journeyId,
        'kind': s.kind.name,
        'title': s.title,
        'text': s.text,
        'photo_path': s.photoPath,
        'photo_url': s.photoUrl,
        'place_name': s.placeName,
        'lat': s.lat,
        'lng': s.lng,
        'recorded_at': s.recordedAt.toUtc().millisecondsSinceEpoch,
        'sync_status': s.syncStatus.name,
        'last_error': s.lastError,
      };

  JourneyStop _stopFromRow(Map<String, Object?> r) => JourneyStop(
        id: r['id'] as String,
        journeyId: r['journey_id'] as String,
        kind: StopKind.fromName(r['kind'] as String?),
        title: r['title'] as String?,
        text: r['text'] as String?,
        photoPath: r['photo_path'] as String?,
        photoUrl: r['photo_url'] as String?,
        placeName: r['place_name'] as String?,
        lat: (r['lat'] as num?)?.toDouble(),
        lng: (r['lng'] as num?)?.toDouble(),
        recordedAt: DateTime.fromMillisecondsSinceEpoch(r['recorded_at'] as int, isUtc: true),
        syncStatus: SyncStatus.values.firstWhere((s) => s.name == r['sync_status'], orElse: () => SyncStatus.pending),
        lastError: r['last_error'] as String?,
      );
}
