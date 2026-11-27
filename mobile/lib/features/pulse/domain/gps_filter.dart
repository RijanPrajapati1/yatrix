import '../../../core/utils/geo.dart';
import 'activity_type.dart';
import 'track_point.dart';

/// Why a fix was or wasn't used.
enum FixVerdict {
  /// Real movement: add it to the route and the distance.
  accepted,

  /// Too inaccurate to trust (indoors, urban canyon, cold start).
  rejectedAccuracy,

  /// Older than (or equal to) the last fix: out of order or duplicated.
  rejectedStale,

  /// Implies a speed no human could reach on this activity: a GPS jump.
  rejectedJump,

  /// Inside the noise radius of the last accepted fix: the rider is standing
  /// still and the GPS is just wandering. Not counted as movement.
  stationary,
}

/// Decides which GPS fixes are real movement. Every fix is compared with the
/// last *accepted* one (the anchor), so slow genuine movement still adds up
/// once it leaves the noise radius, while drift around one spot never does.
class GpsFilter {
  /// Worst horizontal accuracy (m) we will record.
  static const maxAccuracyM = 25.0;

  /// Smallest movement (m) ever counted, however good the accuracy.
  static const minMoveM = 3.0;

  final ActivityType type;
  TrackPoint? _anchor;

  GpsFilter(this.type);

  TrackPoint? get anchor => _anchor;

  /// Forget the anchor, e.g. after a pause, so the gap between the last
  /// pre-pause fix and the first post-resume fix isn't counted as distance.
  void reset() => _anchor = null;

  FixVerdict evaluate(TrackPoint point) {
    if (point.accuracy > maxAccuracyM) return FixVerdict.rejectedAccuracy;

    final anchor = _anchor;
    if (anchor == null) {
      _anchor = point;
      return FixVerdict.accepted;
    }

    final seconds = point.timestamp.difference(anchor.timestamp).inMilliseconds / 1000;
    if (seconds <= 0) return FixVerdict.rejectedStale;

    final meters = distanceKm(
          GeoPoint(anchor.latitude, anchor.longitude),
          GeoPoint(point.latitude, point.longitude),
        ) *
        1000;

    if (meters / seconds > type.maxSpeedMs) return FixVerdict.rejectedJump;

    // Movement must clear the larger of the floor and half of both fixes'
    // uncertainty, otherwise it is indistinguishable from GPS wander.
    final noiseRadius = [minMoveM, point.accuracy / 2, anchor.accuracy / 2].reduce((a, b) => a > b ? a : b);
    if (meters < noiseRadius) return FixVerdict.stationary;

    _anchor = point;
    return FixVerdict.accepted;
  }
}
