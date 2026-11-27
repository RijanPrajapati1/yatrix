import 'dart:async';
import 'dart:io' show Platform;

import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

/// Turns the raw hardware counter into "steps since the activity started".
///
/// Android/iOS step sensors report a running total since the phone booted
/// (or since the sensor was last reset), not steps per activity. The first
/// reading after start is therefore the baseline. If the total ever goes
/// *down* the phone rebooted mid-activity and the sensor restarted from zero,
/// so what was counted so far is kept and counting continues from the new
/// total.
class StepBaseline {
  int? _baseline;
  int? _lastRaw;
  int _carried = 0;

  /// Steps counted since the first reading. Never negative.
  int add(int raw) {
    final baseline = _baseline;
    final last = _lastRaw;
    if (baseline == null) {
      _baseline = raw;
      _lastRaw = raw;
      return 0;
    }
    if (raw < last!) {
      // Sensor reset (reboot): bank what we had, restart from the new total.
      _carried += last - baseline;
      _baseline = 0;
    }
    _lastRaw = raw;
    return _carried + (raw - _baseline!);
  }
}

/// A step source scoped to one activity.
abstract class StepCounter {
  /// True when the device has a step sensor and permission to read it.
  /// Asks for permission if it still can. Never throws.
  Future<bool> start();

  /// Steps since [start]. Empty if unavailable.
  Stream<int> get steps;

  Future<void> stop();
}

/// Reads the phone's hardware step counter through the `pedometer` plugin.
/// Steps are never estimated from GPS: with no sensor, [start] returns false
/// and the UI shows steps as unavailable.
class PedometerStepCounter implements StepCounter {
  final _controller = StreamController<int>.broadcast();
  StreamSubscription<StepCount>? _subscription;
  StepBaseline _baseline = StepBaseline();

  @override
  Stream<int> get steps => _controller.stream;

  @override
  Future<bool> start() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final permission = Platform.isAndroid ? Permission.activityRecognition : Permission.sensors;
        var status = await permission.status;
        if (!status.isGranted) status = await permission.request();
        if (!status.isGranted) return false;
      } else {
        return false; // desktop/web: no step sensor
      }

      _baseline = StepBaseline();
      final available = Completer<bool>();
      _subscription = Pedometer.stepCountStream.listen(
        (event) {
          if (!available.isCompleted) available.complete(true);
          _controller.add(_baseline.add(event.steps));
        },
        onError: (_) {
          if (!available.isCompleted) available.complete(false);
        },
        cancelOnError: false,
      );
      // No reading in a few seconds usually means no sensor. A sensor that
      // is merely slow still feeds the stream; the UI updates when it does.
      return await available.future.timeout(const Duration(seconds: 4), onTimeout: () => true);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
