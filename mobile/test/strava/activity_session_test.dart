import 'package:flutter_test/flutter_test.dart';
import 'package:yatrix/features/strava/domain/activity_session.dart';
import 'package:yatrix/features/strava/domain/activity_type.dart';
import 'package:yatrix/features/strava/domain/gps_filter.dart';
import 'package:yatrix/features/strava/domain/track_point.dart';

final t0 = DateTime.utc(2026, 1, 1, 8);

/// ~1.11 m per 0.00001 degrees of latitude.
TrackPoint pt(int seconds, double lat, {double lng = 85.3, double acc = 5, double alt = 1300}) =>
    TrackPoint(
      latitude: lat,
      longitude: lng,
      altitude: alt,
      accuracy: acc,
      timestamp: t0.add(Duration(seconds: seconds)),
    );

void main() {
  group('GpsFilter', () {
    test('rejects inaccurate fixes', () {
      final f = GpsFilter(ActivityType.running);
      expect(f.evaluate(pt(0, 27.0, acc: 80)), FixVerdict.rejectedAccuracy);
      expect(f.anchor, isNull);
    });

    test('rejects a GPS jump', () {
      final f = GpsFilter(ActivityType.walking);
      expect(f.evaluate(pt(0, 27.0)), FixVerdict.accepted);
      // ~1.1 km in 1 second
      expect(f.evaluate(pt(1, 27.01)), FixVerdict.rejectedJump);
    });

    test('treats wander inside the noise radius as stationary', () {
      final f = GpsFilter(ActivityType.walking);
      f.evaluate(pt(0, 27.0));
      expect(f.evaluate(pt(2, 27.00001)), FixVerdict.stationary); // ~1 m
    });

    test('rejects stale or duplicate timestamps', () {
      final f = GpsFilter(ActivityType.walking);
      f.evaluate(pt(10, 27.0));
      expect(f.evaluate(pt(10, 27.0005)), FixVerdict.rejectedStale);
      expect(f.evaluate(pt(5, 27.0005)), FixVerdict.rejectedStale);
    });

    test('slow real movement still accumulates past the noise radius', () {
      final f = GpsFilter(ActivityType.walking);
      f.evaluate(pt(0, 27.0));
      var accepted = 0;
      // 1 m steps every 2 s: each is below the 3 m floor, but the distance
      // from the anchor keeps growing until it clears it.
      for (var i = 1; i <= 10; i++) {
        if (f.evaluate(pt(i * 2, 27.0 + i * 0.00001)) == FixVerdict.accepted) accepted++;
      }
      expect(accepted, greaterThan(0));
    });
  });

  group('ActivitySession', () {
    test('sums distance along an accepted route', () {
      final s = ActivitySession(type: ActivityType.running)..start(t0);
      // 0.001 deg lat ~ 111 m, every 30 s (3.7 m/s)
      for (var i = 0; i <= 5; i++) {
        s.addPoint(pt(i * 30, 27.0 + i * 0.001));
      }
      final stats = s.snapshot(t0.add(const Duration(seconds: 150)));
      expect(stats.distanceKm, closeTo(0.556, 0.01));
      expect(stats.duration, const Duration(seconds: 150));
      expect(stats.averageSpeedKmh, closeTo(13.3, 0.6));
      expect(stats.averagePaceMinKm, closeTo(4.5, 0.2));
      expect(stats.caloriesEstimated, greaterThan(0));
    });

    test('does not count stationary drift as distance', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      for (var i = 0; i < 20; i++) {
        s.addPoint(pt(i * 3, 27.0 + (i.isEven ? 0.00001 : 0), lng: 85.3 + (i % 3) * 0.000005));
      }
      expect(s.snapshot(t0.add(const Duration(seconds: 60))).distanceKm, lessThan(0.005));
    });

    test('pause excludes paused time and the gap distance', () {
      final s = ActivitySession(type: ActivityType.cycling)..start(t0);
      s.addPoint(pt(0, 27.0));
      s.addPoint(pt(20, 27.001));
      s.pause(t0.add(const Duration(seconds: 20)));
      // Ten minutes later, somewhere else entirely:
      final resumeAt = t0.add(const Duration(minutes: 10));
      s.resume(resumeAt);
      s.addPoint(TrackPoint(
        latitude: 27.05,
        longitude: 85.3,
        accuracy: 5,
        timestamp: resumeAt.add(const Duration(seconds: 1)),
      ));
      s.addPoint(TrackPoint(
        latitude: 27.051,
        longitude: 85.3,
        accuracy: 5,
        timestamp: resumeAt.add(const Duration(seconds: 21)),
      ));
      final stats = s.snapshot(resumeAt.add(const Duration(seconds: 21)));
      expect(stats.distanceKm, closeTo(0.222, 0.01)); // two 111 m legs, no gap
      expect(stats.duration, const Duration(seconds: 41));
    });

    test('paused statistics are frozen', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      s.pause(t0.add(const Duration(seconds: 30)));
      final a = s.snapshot(t0.add(const Duration(seconds: 40)));
      final b = s.snapshot(t0.add(const Duration(minutes: 5)));
      expect(a.duration, b.duration);
      expect(b.currentSpeedKmh, 0);
    });

    test('finishing without moving yields zeros, not NaN', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      s.finish(t0.add(const Duration(seconds: 12)));
      final stats = s.snapshot(t0.add(const Duration(seconds: 12)));
      expect(stats.distanceKm, 0);
      expect(stats.averageSpeedKmh, 0);
      expect(stats.averagePaceMinKm, isNull);
      expect(stats.duration, const Duration(seconds: 12));
    });

    test('elevation gain ignores noise but counts real climbs', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      final alts = [1300.0, 1301.0, 1299.5, 1300.5, 1305.0, 1310.0, 1308.0, 1312.0];
      for (var i = 0; i < alts.length; i++) {
        s.addPoint(pt(i * 10, 27.0 + i * 0.0001, alt: alts[i]));
      }
      final gain = s.snapshot(t0.add(const Duration(seconds: 80))).elevationGainM;
      expect(gain, inInclusiveRange(10.0, 13.0));
    });

    test('steps are null until a sensor reports them', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      expect(s.snapshot(t0).steps, isNull);
      s.setSteps(120);
      expect(s.snapshot(t0).steps, 120);
    });

    test('cannot be started twice', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      expect(() => s.start(t0), throwsStateError);
    });

    test('ignores fixes while paused', () {
      final s = ActivitySession(type: ActivityType.walking)..start(t0);
      s.pause(t0);
      s.addPoint(pt(5, 27.0));
      expect(s.points, isEmpty);
    });
  });
}
