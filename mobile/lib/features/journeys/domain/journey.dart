import '../../pulse/domain/activity_record.dart' show SyncStatus;
import 'package:skeletonizer/skeletonizer.dart' show BoneMock;

export '../../pulse/domain/activity_record.dart' show SyncStatus;

/// Who can see a journey. Private is the default.
enum JourneyVisibility {
  private('Only me'),
  followers('Followers'),
  public('Everyone');

  const JourneyVisibility(this.label);
  final String label;

  static JourneyVisibility fromName(String? name) =>
      JourneyVisibility.values.firstWhere((v) => v.name == name, orElse: () => JourneyVisibility.private);
}

/// A trip that can last days or weeks: a recorded route plus stops along it.
/// The id is generated on the phone so uploads are idempotent.
class Journey {
  final String id;
  final String title;
  final String description;
  final DateTime startDate;

  /// Null while the journey is still open.
  final DateTime? endDate;
  final JourneyVisibility visibility;
  final double distanceKm;
  final int pointCount;

  /// Route points with seq below this are confirmed uploaded.
  final int pointsUploaded;
  final int stopCount;
  final String? coverUrl;
  final SyncStatus syncStatus;
  final String? lastError;

  /// False for journeys pulled from the server whose route isn't stored here.
  final bool hasLocalPoints;

  const Journey({
    required this.id,
    required this.title,
    required this.startDate,
    this.description = '',
    this.endDate,
    this.visibility = JourneyVisibility.private,
    this.distanceKm = 0,
    this.pointCount = 0,
    this.pointsUploaded = 0,
    this.stopCount = 0,
    this.coverUrl,
    this.syncStatus = SyncStatus.pending,
    this.lastError,
    this.hasLocalPoints = true,
  });

  /// Placeholder shown while journeys load (see `AsyncListView`).
  factory Journey.skeleton({String id = 'skeleton'}) => Journey(
        id: id,
        title: BoneMock.title,
        startDate: DateTime(2030),
        endDate: DateTime(2030, 1, 3),
        distanceKm: 42,
        stopCount: 5,
      );

  bool get isOpen => endDate == null;

  /// Calendar days covered, counting the first day ("Day 1").
  int dayCount([DateTime? now]) {
    final end = (endDate ?? now ?? DateTime.now()).toLocal();
    final start = startDate.toLocal();
    final days = DateTime(end.year, end.month, end.day).difference(DateTime(start.year, start.month, start.day)).inDays;
    return days < 0 ? 1 : days + 1;
  }

  Journey copyWith({
    String? title,
    String? description,
    DateTime? endDate,
    bool clearEndDate = false,
    JourneyVisibility? visibility,
    double? distanceKm,
    int? pointCount,
    int? pointsUploaded,
    int? stopCount,
    String? coverUrl,
    SyncStatus? syncStatus,
    String? lastError,
    bool clearError = false,
    bool? hasLocalPoints,
  }) =>
      Journey(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        startDate: startDate,
        endDate: clearEndDate ? null : (endDate ?? this.endDate),
        visibility: visibility ?? this.visibility,
        distanceKm: distanceKm ?? this.distanceKm,
        pointCount: pointCount ?? this.pointCount,
        pointsUploaded: pointsUploaded ?? this.pointsUploaded,
        stopCount: stopCount ?? this.stopCount,
        coverUrl: coverUrl ?? this.coverUrl,
        syncStatus: syncStatus ?? this.syncStatus,
        lastError: clearError ? null : (lastError ?? this.lastError),
        hasLocalPoints: hasLocalPoints ?? this.hasLocalPoints,
      );

  /// Body for `POST /journeys` (idempotent). The server keeps any field that
  /// is omitted and clears one sent as null, so clearable fields are always
  /// sent: reopening a journey must be able to remove its end date.
  Map<String, Object?> toApiJson() => {
        'id': id,
        'title': title,
        'description': description,
        'startDate': startDate.toUtc().toIso8601String(),
        'endDate': endDate?.toUtc().toIso8601String(),
        'visibility': visibility.name,
        'distanceKm': distanceKm,
        'coverUrl': coverUrl,
      };

  factory Journey.fromApiJson(Map<String, dynamic> json) {
    final count = (json['pointCount'] as num?)?.toInt() ?? 0;
    return Journey(
      id: json['id'] as String,
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] == null ? null : DateTime.parse(json['endDate'] as String),
      visibility: JourneyVisibility.fromName(json['visibility'] as String?),
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      pointCount: count,
      pointsUploaded: count,
      stopCount: (json['stopCount'] as num?)?.toInt() ?? 0,
      coverUrl: json['coverUrl'] as String?,
      syncStatus: SyncStatus.synced,
      hasLocalPoints: false,
    );
  }
}

enum StopKind {
  note('Note'),
  photo('Photo'),
  place('Place');

  const StopKind(this.label);
  final String label;

  static StopKind fromName(String? name) => StopKind.values.firstWhere((k) => k.name == name, orElse: () => StopKind.note);
}

/// One moment along a journey: a note, a photo or a named place.
class JourneyStop {
  final String id;
  final String journeyId;
  final StopKind kind;
  final String? title;
  final String? text;

  /// Photo file on this phone (until it is uploaded) and its server URL.
  final String? photoPath;
  final String? photoUrl;
  final String? placeName;
  final double? lat;
  final double? lng;
  final DateTime recordedAt;
  final SyncStatus syncStatus;
  final String? lastError;

  const JourneyStop({
    required this.id,
    required this.journeyId,
    required this.kind,
    required this.recordedAt,
    this.title,
    this.text,
    this.photoPath,
    this.photoUrl,
    this.placeName,
    this.lat,
    this.lng,
    this.syncStatus = SyncStatus.pending,
    this.lastError,
  });

  bool get hasLocation => lat != null && lng != null;

  JourneyStop copyWith({
    String? title,
    String? text,
    String? photoUrl,
    String? placeName,
    SyncStatus? syncStatus,
    String? lastError,
    bool clearError = false,
  }) =>
      JourneyStop(
        id: id,
        journeyId: journeyId,
        kind: kind,
        recordedAt: recordedAt,
        title: title ?? this.title,
        text: text ?? this.text,
        photoPath: photoPath,
        photoUrl: photoUrl ?? this.photoUrl,
        placeName: placeName ?? this.placeName,
        lat: lat,
        lng: lng,
        syncStatus: syncStatus ?? this.syncStatus,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );

  /// Body for `POST /journeys/:id/stops` (idempotent). Optional fields are
  /// sent as null when empty so an edit that clears one really clears it.
  Map<String, Object?> toApiJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'text': text,
        'photoUrl': photoUrl,
        'placeName': placeName,
        'lat': lat,
        'lng': lng,
        'recordedAt': recordedAt.toUtc().toIso8601String(),
      };

  factory JourneyStop.fromApiJson(Map<String, dynamic> json) => JourneyStop(
        id: json['id'] as String,
        journeyId: json['journeyId'] as String,
        kind: StopKind.fromName(json['kind'] as String?),
        title: json['title'] as String?,
        text: json['text'] as String?,
        photoUrl: json['photoUrl'] as String?,
        placeName: json['placeName'] as String?,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        recordedAt: DateTime.parse(json['recordedAt'] as String),
        syncStatus: SyncStatus.synced,
      );
}
