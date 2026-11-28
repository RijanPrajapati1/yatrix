/// One accepted GPS fix. Plain data, no plugin types, so it can be stored,
/// uploaded and used in tests without a device.
class TrackPoint {
  final double latitude;
  final double longitude;
  final double altitude; // metres
  final double accuracy; // metres (horizontal)
  final double speed; // m/s as reported by the device, -1 if unknown
  final double heading; // degrees, -1 if unknown
  final DateTime timestamp;

  const TrackPoint({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.altitude = 0,
    this.accuracy = 0,
    this.speed = -1,
    this.heading = -1,
  });

  Map<String, Object?> toJson() => {
        'lat': latitude,
        'lng': longitude,
        'alt': altitude,
        'acc': accuracy,
        'spd': speed,
        'hdg': heading,
        't': timestamp.toUtc().millisecondsSinceEpoch,
      };

  factory TrackPoint.fromJson(Map<String, Object?> json) => TrackPoint(
        latitude: (json['lat'] as num).toDouble(),
        longitude: (json['lng'] as num).toDouble(),
        altitude: (json['alt'] as num?)?.toDouble() ?? 0,
        accuracy: (json['acc'] as num?)?.toDouble() ?? 0,
        speed: (json['spd'] as num?)?.toDouble() ?? -1,
        heading: (json['hdg'] as num?)?.toDouble() ?? -1,
        timestamp: DateTime.fromMillisecondsSinceEpoch((json['t'] as num).toInt(), isUtc: true),
      );
}
