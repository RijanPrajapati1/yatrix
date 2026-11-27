import 'activity_stats.dart';
import 'activity_type.dart';

/// Where an activity stands on its way to the server.
enum SyncStatus {
  /// Being recorded, or finished but not yet saved/discarded by the rider.
  /// Never uploaded in this state; an app restart offers to recover it.
  draft,

  /// Saved by the rider, waiting for a connection to upload.
  pending,

  /// The server confirmed the activity and every route point.
  synced,

  /// The last upload attempt failed; it is retried on the next trigger.
  failed,
}

enum RecordStatus { recording, paused, finished }

/// One activity as stored on the device (and mirrored on the server).
/// The id is generated on the phone, which is what makes uploads idempotent:
/// sending the same activity twice updates it instead of duplicating it.
class ActivityRecord {
  final String id;
  final ActivityType type;
  final RecordStatus status;
  final SyncStatus syncStatus;
  final DateTime startTime;
  final DateTime? endTime;
  final int durationSec;
  final double distanceKm;
  final double averageSpeedKmh;
  final double maxSpeedKmh;
  final double? averagePaceMinKm;

  /// Null means the device had no step sensor (not "zero steps").
  final int? steps;
  final double calories;
  final double elevationGainM;

  /// How many route points exist locally / on the server.
  final int pointCount;

  /// Route points with seq below this are confirmed uploaded.
  final int pointsUploaded;

  /// Whether the route is stored on this device (false for activities pulled
  /// from the server, whose route is fetched on demand).
  final bool hasLocalPoints;
  final String? lastError;

  const ActivityRecord({
    required this.id,
    required this.type,
    required this.startTime,
    this.status = RecordStatus.recording,
    this.syncStatus = SyncStatus.draft,
    this.endTime,
    this.durationSec = 0,
    this.distanceKm = 0,
    this.averageSpeedKmh = 0,
    this.maxSpeedKmh = 0,
    this.averagePaceMinKm,
    this.steps,
    this.calories = 0,
    this.elevationGainM = 0,
    this.pointCount = 0,
    this.pointsUploaded = 0,
    this.hasLocalPoints = true,
    this.lastError,
  });

  ActivityStats get stats => ActivityStats(
        distanceKm: distanceKm,
        duration: Duration(seconds: durationSec),
        averageSpeedKmh: averageSpeedKmh,
        maxSpeedKmh: maxSpeedKmh,
        averagePaceMinKm: averagePaceMinKm,
        elevationGainM: elevationGainM,
        caloriesEstimated: calories,
        steps: steps,
      );

  ActivityRecord copyWith({
    RecordStatus? status,
    SyncStatus? syncStatus,
    DateTime? endTime,
    ActivityStats? stats,
    int? pointCount,
    int? pointsUploaded,
    bool? hasLocalPoints,
    String? lastError,
    bool clearError = false,
  }) {
    return ActivityRecord(
      id: id,
      type: type,
      startTime: startTime,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      endTime: endTime ?? this.endTime,
      durationSec: stats?.duration.inSeconds ?? durationSec,
      distanceKm: stats?.distanceKm ?? distanceKm,
      averageSpeedKmh: stats?.averageSpeedKmh ?? averageSpeedKmh,
      maxSpeedKmh: stats?.maxSpeedKmh ?? maxSpeedKmh,
      averagePaceMinKm: stats != null ? stats.averagePaceMinKm : averagePaceMinKm,
      steps: stats != null ? stats.steps : steps,
      calories: stats?.caloriesEstimated ?? calories,
      elevationGainM: stats?.elevationGainM ?? elevationGainM,
      pointCount: pointCount ?? this.pointCount,
      pointsUploaded: pointsUploaded ?? this.pointsUploaded,
      hasLocalPoints: hasLocalPoints ?? this.hasLocalPoints,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  /// Body for `POST /activities`.
  Map<String, Object?> toApiJson() => {
        'id': id,
        'type': type.name,
        'startTime': startTime.toUtc().toIso8601String(),
        if (endTime != null) 'endTime': endTime!.toUtc().toIso8601String(),
        'durationSec': durationSec,
        'distanceKm': distanceKm,
        'avgSpeedKmh': averageSpeedKmh,
        'maxSpeedKmh': maxSpeedKmh,
        if (averagePaceMinKm != null) 'avgPaceMinKm': averagePaceMinKm,
        if (steps != null) 'steps': steps,
        'calories': calories,
        'elevationGainM': elevationGainM,
      };

  /// From a server activity (already synced, route not downloaded yet).
  factory ActivityRecord.fromApiJson(Map<String, dynamic> json) {
    double d(String k) => (json[k] as num?)?.toDouble() ?? 0;
    final count = (json['pointCount'] as num?)?.toInt() ?? 0;
    return ActivityRecord(
      id: json['id'] as String,
      type: ActivityType.fromName(json['type'] as String?),
      status: RecordStatus.finished,
      syncStatus: SyncStatus.synced,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] == null ? null : DateTime.parse(json['endTime'] as String),
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      distanceKm: d('distanceKm'),
      averageSpeedKmh: d('avgSpeedKmh'),
      maxSpeedKmh: d('maxSpeedKmh'),
      averagePaceMinKm: (json['avgPaceMinKm'] as num?)?.toDouble(),
      steps: (json['steps'] as num?)?.toInt(),
      calories: d('calories'),
      elevationGainM: d('elevationGainM'),
      pointCount: count,
      pointsUploaded: count,
      hasLocalPoints: false,
    );
  }
}
