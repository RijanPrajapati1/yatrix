import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yatrix/features/pulse/domain/activity_session.dart';
import 'package:yatrix/features/pulse/domain/activity_type.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/providers/tracking_controller.dart';
import 'package:yatrix/features/pulse/services/location_source.dart';
import 'package:yatrix/features/pulse/services/step_counter.dart';

class FakeSource implements LocationSource {
  LocationReadiness readiness = LocationReadiness.ready;
  final fixes = StreamController<TrackPoint>.broadcast();
  final service = StreamController<bool>.broadcast();
  int ensureCalls = 0;
  bool throwOnReady = false;
  bool throwOnPositions = false;

  @override
  Future<LocationReadiness> ensureReady() async {
    ensureCalls++;
    if (throwOnReady) throw UnsupportedError('no location plugin');
    return readiness;
  }

  @override
  Stream<TrackPoint> positions(ActivityType type) {
    if (throwOnPositions) throw UnsupportedError('no location plugin');
    return fixes.stream;
  }
  @override
  Stream<TrackPoint> journeyPositions() => fixes.stream;
  @override
  Stream<bool> serviceEnabledChanges() => service.stream;
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<void> openAppSettings() async {}
}

class FakeSteps implements StepCounter {
  FakeSteps({this.available = true});
  final bool available;
  final controller = StreamController<int>.broadcast();
  bool stopped = false;

  @override
  Future<bool> start() async => available;
  @override
  Stream<int> get steps => controller.stream;
  @override
  Future<void> stop() async => stopped = true;
}

void main() {
  late FakeSource source;
  late DateTime clock;
  late TrackingController controller;

  TrackPoint fix(int seconds, double lat) => TrackPoint(
        latitude: lat,
        longitude: 85.3,
        accuracy: 5,
        timestamp: DateTime.utc(2026, 1, 1).add(Duration(seconds: seconds)),
      );

  setUp(() {
    source = FakeSource();
    clock = DateTime.utc(2026, 1, 1);
    controller = TrackingController(source, now: () => clock);
  });
  tearDown(() => controller.dispose());

  test('permission denied does not start and reports why', () async {
    source.readiness = LocationReadiness.permissionDeniedForever;
    expect(await controller.start(ActivityType.running), isFalse);
    expect(controller.state.status, SessionStatus.idle);
    expect(controller.state.issue, TrackingIssue.permissionDeniedForever);
  });

  test('GPS disabled does not start', () async {
    source.readiness = LocationReadiness.serviceDisabled;
    expect(await controller.start(ActivityType.walking), isFalse);
    expect(controller.state.issue, TrackingIssue.gpsDisabled);
  });

  test('a second start while tracking is ignored', () async {
    expect(await controller.start(ActivityType.running), isTrue);
    expect(await controller.start(ActivityType.cycling), isFalse);
    expect(controller.state.type, ActivityType.running);
  });

  test('simultaneous starts create one session', () async {
    final results = await Future.wait([
      controller.start(ActivityType.running),
      controller.start(ActivityType.running),
    ]);
    expect(results.where((r) => r).length, 1);
  });

  test('accepted fixes grow the route and distance', () async {
    await controller.start(ActivityType.running);
    clock = clock.add(const Duration(seconds: 60));
    source.fixes.add(fix(0, 27.0));
    source.fixes.add(fix(30, 27.001));
    source.fixes.add(fix(60, 27.002));
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.route.length, 3);
    expect(controller.state.stats.distanceKm, closeTo(0.222, 0.01));
  });

  test('GPS switched off mid-activity raises an issue, back on clears it', () async {
    await controller.start(ActivityType.running);
    source.service.add(false);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.issue, TrackingIssue.gpsDisabled);
    source.service.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.issue, TrackingIssue.none);
  });

  test('pause freezes duration, finish keeps the route', () async {
    await controller.start(ActivityType.walking);
    clock = clock.add(const Duration(seconds: 30));
    controller.pause();
    expect(controller.state.status, SessionStatus.paused);
    clock = clock.add(const Duration(minutes: 5));
    controller.resume();
    clock = clock.add(const Duration(seconds: 10));
    controller.finish();
    expect(controller.state.status, SessionStatus.finished);
    expect(controller.state.stats.duration, const Duration(seconds: 40));
  });

  test('can start a fresh activity after reset', () async {
    await controller.start(ActivityType.walking);
    controller.finish();
    controller.reset();
    expect(await controller.start(ActivityType.cycling), isTrue);
    expect(controller.state.type, ActivityType.cycling);
  });

  group('clock', () {
    test('keeps ticking even when the location stream cannot start', () async {
      source.throwOnPositions = true;
      expect(await controller.start(ActivityType.running), isTrue);
      expect(controller.state.issue, TrackingIssue.unavailable);

      clock = clock.add(const Duration(seconds: 7));
      await Future<void>.delayed(const Duration(milliseconds: 1100)); // real 1 s tick
      expect(controller.state.stats.duration, const Duration(seconds: 7));
      expect(controller.elapsed(), const Duration(seconds: 7));
    });

    test('elapsed() moves with the clock and freezes while paused', () async {
      await controller.start(ActivityType.walking);
      clock = clock.add(const Duration(seconds: 3));
      expect(controller.elapsed(), const Duration(seconds: 3));
      controller.pause();
      clock = clock.add(const Duration(minutes: 1));
      expect(controller.elapsed(), const Duration(seconds: 3));
      controller.resume();
      clock = clock.add(const Duration(seconds: 2));
      expect(controller.elapsed(), const Duration(seconds: 5));
    });

    test('a location plugin that throws does not leave a half-started session', () async {
      source.throwOnReady = true;
      expect(await controller.start(ActivityType.running), isFalse);
      expect(controller.state.status, SessionStatus.idle);
      expect(controller.state.issue, TrackingIssue.unavailable);
    });
  });

  group('steps', () {
    test('come from the sensor and are flagged available', () async {
      final steps = FakeSteps();
      final c = TrackingController(source, steps: steps, now: () => clock);
      addTearDown(c.dispose);
      await c.start(ActivityType.walking);
      await Future<void>.delayed(Duration.zero);
      steps.controller.add(42);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.stepsAvailable, isTrue);
      expect(c.state.stats.steps, 42);
    });

    test('stay null (never faked) when the device has no sensor', () async {
      final c = TrackingController(source, steps: FakeSteps(available: false), now: () => clock);
      addTearDown(c.dispose);
      await c.start(ActivityType.walking);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.stepsAvailable, isFalse);
      expect(c.state.stats.steps, isNull);
    });

    test('sensor is released when the activity finishes', () async {
      final steps = FakeSteps();
      final c = TrackingController(source, steps: steps, now: () => clock);
      addTearDown(c.dispose);
      await c.start(ActivityType.walking);
      c.finish();
      expect(steps.stopped, isTrue);
    });
  });
}
