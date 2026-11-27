import 'dart:collection';

import '../../../core/utils/geo.dart';
import 'activity_stats.dart';
import 'activity_type.dart';
import 'gps_filter.dart';
import 'track_point.dart';

enum SessionStatus { idle, active, paused, finished }

/// The statistics engine for one activity: feed it GPS fixes and clock
/// events and it keeps distance, time, speed, pace, elevation and calories.
/// No UI, no plugins and no wall clock of its own (every method takes the
/// time), so it is deterministic and unit-testable.
class ActivitySession {
  /// Elevation changes smaller than this are barometer/GPS noise.
  static const elevationThresholdM = 3.0;

  /// How far back "current speed" looks.
  static const speedWindow = Duration(seconds: 10);

  /// Below this the rider is considered stopped (no pace shown).
  static const stoppedKmh = 0.5;

  final ActivityType type;
  final double weightKg;
  final GpsFilter _filter;

  ActivitySession({required this.type, this.weightKg = 70}) : _filter = GpsFilter(type);

  SessionStatus _status = SessionStatus.idle;
  DateTime? _startedAt;
  DateTime? _finishedAt;
  DateTime? _segmentStart; // start of the current un-paused stretch
  Duration _accumulated = Duration.zero; // closed un-paused stretches

  final List<TrackPoint> _points = [];
  double _distanceKm = 0;
  double _maxSpeedKmh = 0;
  double _elevationGainM = 0;
  double? _altitudeRef;
  double _calories = 0;
  int? _steps;
  TrackPoint? _lastCounted;
  final Queue<({DateTime t, double km})> _window = Queue();

  SessionStatus get status => _status;
  DateTime? get startedAt => _startedAt;
  DateTime? get finishedAt => _finishedAt;
  List<TrackPoint> get points => List.unmodifiable(_points);

  void start(DateTime now) {
    if (_status != SessionStatus.idle) {
      throw StateError('Session already started');
    }
    _status = SessionStatus.active;
    _startedAt = now;
    _segmentStart = now;
  }

  void pause(DateTime now) {
    if (_status != SessionStatus.active) return;
    _accumulated += now.difference(_segmentStart!);
    _segmentStart = null;
    _status = SessionStatus.paused;
    _window.clear();
  }

  void resume(DateTime now) {
    if (_status != SessionStatus.paused) return;
    _segmentStart = now;
    _status = SessionStatus.active;
    // Whatever the rider did while paused is not part of the activity, so the
    // next fix starts a fresh segment instead of adding a straight line.
    _filter.reset();
    _lastCounted = null;
  }

  void finish(DateTime now) {
    if (_status == SessionStatus.finished || _status == SessionStatus.idle) return;
    if (_status == SessionStatus.active) {
      _accumulated += now.difference(_segmentStart!);
      _segmentStart = null;
    }
    _finishedAt = now;
    _status = SessionStatus.finished;
  }

  /// Total from the hardware step sensor since the activity began. Pass null
  /// when the device has no sensor, so steps are never faked.
  void setSteps(int? steps) => _steps = steps;

  /// Offers one GPS fix. Returns what the filter decided; only [accepted]
  /// fixes change the numbers.
  FixVerdict addPoint(TrackPoint point) {
    if (_status != SessionStatus.active) return FixVerdict.stationary;

    final previous = _filter.anchor;
    final verdict = _filter.evaluate(point);
    if (verdict != FixVerdict.accepted) return verdict;

    _points.add(point);
    _trackElevation(point.altitude);

    if (previous != null) {
      final km = distanceKm(
        GeoPoint(previous.latitude, previous.longitude),
        GeoPoint(point.latitude, point.longitude),
      );
      _distanceKm += km;
      _window.addLast((t: point.timestamp, km: _distanceKm));
      while (_window.length > 1 && point.timestamp.difference(_window.first.t) > speedWindow) {
        _window.removeFirst();
      }
      final speed = _windowSpeedKmh();
      if (speed > _maxSpeedKmh && speed <= type.maxSpeedMs * 3.6) _maxSpeedKmh = speed;

      final hours = point.timestamp.difference(previous.timestamp).inMilliseconds / 3600000;
      if (hours > 0) {
        final segmentKmh = km / hours;
        _calories += type.metFor(segmentKmh) * weightKg * hours;
      }
    } else {
      _window.addLast((t: point.timestamp, km: _distanceKm));
    }
    _lastCounted = point;
    return verdict;
  }

  void _trackElevation(double altitude) {
    final ref = _altitudeRef;
    if (ref == null) {
      _altitudeRef = altitude;
      return;
    }
    if (altitude - ref >= elevationThresholdM) {
      _elevationGainM += altitude - ref;
      _altitudeRef = altitude;
    } else if (ref - altitude >= elevationThresholdM) {
      _altitudeRef = altitude;
    }
  }

  double _windowSpeedKmh() {
    if (_window.length < 2) return 0;
    final first = _window.first;
    final last = _window.last;
    final hours = last.t.difference(first.t).inMilliseconds / 3600000;
    if (hours <= 0) return 0;
    return (last.km - first.km) / hours;
  }

  Duration duration(DateTime now) {
    if (_status == SessionStatus.active) return _accumulated + now.difference(_segmentStart!);
    return _accumulated;
  }

  ActivityStats snapshot(DateTime now) {
    final elapsed = duration(now);
    final hours = elapsed.inMilliseconds / 3600000;
    final averageKmh = hours > 0 ? _distanceKm / hours : 0.0;

    // A stale window means no accepted fix lately: the rider has stopped.
    var currentKmh = _windowSpeedKmh();
    final last = _lastCounted;
    if (_status != SessionStatus.active ||
        last == null ||
        now.difference(last.timestamp) > speedWindow) {
      currentKmh = 0;
    }

    return ActivityStats(
      distanceKm: _distanceKm,
      duration: elapsed,
      currentSpeedKmh: currentKmh,
      averageSpeedKmh: averageKmh,
      maxSpeedKmh: _maxSpeedKmh,
      currentPaceMinKm: currentKmh >= stoppedKmh ? 60 / currentKmh : null,
      averagePaceMinKm: averageKmh >= stoppedKmh ? 60 / averageKmh : null,
      elevationGainM: _elevationGainM,
      caloriesEstimated: _calories,
      steps: _steps,
    );
  }
}
