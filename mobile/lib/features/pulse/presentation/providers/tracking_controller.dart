// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/activity_record.dart';
import '../../domain/activity_session.dart';
import '../../domain/activity_stats.dart';
import '../../domain/activity_type.dart';
import '../../domain/gps_filter.dart';
import '../../domain/track_point.dart';
import '../../services/activity_recorder.dart';
import '../../services/location_source.dart';
import '../../services/step_counter.dart';
import 'pulse_providers.dart';

/// Something the user may need to act on while tracking.
enum TrackingIssue {
  none,
  permissionDenied,
  permissionDeniedForever,
  gpsDisabled,

  /// Tracking, but no usable fix for a while (tunnel, indoors).
  signalLost,

  /// Location can't be read on this device at all (no GPS hardware or no
  /// location plugin, e.g. a desktop computer).
  unavailable,
}

class TrackingState {
  final SessionStatus status;
  final ActivityType type;
  final ActivityStats stats;
  final List<TrackPoint> route;
  final TrackPoint? lastFix;
  final TrackingIssue issue;

  /// Whether a hardware step sensor is feeding [ActivityStats.steps]. When
  /// false the UI shows steps as unavailable instead of a made-up number.
  final bool stepsAvailable;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  const TrackingState({
    this.status = SessionStatus.idle,
    this.type = ActivityType.running,
    this.stats = ActivityStats.empty,
    this.route = const [],
    this.lastFix,
    this.issue = TrackingIssue.none,
    this.stepsAvailable = false,
    this.startedAt,
    this.finishedAt,
  });

  bool get isTracking => status == SessionStatus.active || status == SessionStatus.paused;

  TrackingState copyWith({
    SessionStatus? status,
    ActivityType? type,
    ActivityStats? stats,
    List<TrackPoint>? route,
    TrackPoint? lastFix,
    TrackingIssue? issue,
    bool? stepsAvailable,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) =>
      TrackingState(
        status: status ?? this.status,
        type: type ?? this.type,
        stats: stats ?? this.stats,
        route: route ?? this.route,
        lastFix: lastFix ?? this.lastFix,
        issue: issue ?? this.issue,
        stepsAvailable: stepsAvailable ?? this.stepsAvailable,
        startedAt: startedAt ?? this.startedAt,
        finishedAt: finishedAt ?? this.finishedAt,
      );
}

/// Owns the one tracking session: GPS subscription, the statistics engine and
/// the lifecycle (start, pause, resume, finish). Widgets only watch the state.
class TrackingController extends StateNotifier<TrackingState> {
  /// No accepted fix for this long while active means the signal is lost.
  static const signalLostAfter = Duration(seconds: 15);

  final LocationSource _source;
  final StepCounter? _steps;
  final ActivityRecorder? _recorder;
  final DateTime Function() _now;

  /// How often the live numbers are written to the database.
  static const checkpointEvery = 5;

  TrackingController(this._source, {StepCounter? steps, ActivityRecorder? recorder, DateTime Function()? now})
      : _steps = steps,
        _recorder = recorder,
        _now = now ?? DateTime.now,
        super(const TrackingState());

  ActivitySession? _session;
  StreamSubscription<TrackPoint>? _positions;
  StreamSubscription<bool>? _service;
  StreamSubscription<int>? _stepSub;
  Timer? _ticker;
  DateTime? _lastAcceptedAt;
  bool _starting = false;
  int _ticks = 0;

  /// Starts a session. Returns false (and sets [TrackingState.issue]) when it
  /// cannot: permission or GPS missing. A second call while a session is
  /// running is ignored, so two sessions can never run at once.
  Future<bool> start(ActivityType type, {double weightKg = 70}) async {
    if (state.isTracking || _starting) return false;
    _starting = true;
    try {
      return await _startChecked(type, weightKg);
    } finally {
      _starting = false;
    }
  }

  Future<bool> _startChecked(ActivityType type, double weightKg) async {
    LocationReadiness readiness;
    try {
      readiness = await _source.ensureReady().timeout(const Duration(seconds: 15));
    } catch (_) {
      state = state.copyWith(type: type, issue: TrackingIssue.unavailable);
      return false;
    }
    if (readiness != LocationReadiness.ready) {
      state = state.copyWith(
        type: type,
        issue: switch (readiness) {
          LocationReadiness.serviceDisabled => TrackingIssue.gpsDisabled,
          LocationReadiness.permissionDenied => TrackingIssue.permissionDenied,
          _ => TrackingIssue.permissionDeniedForever,
        },
      );
      return false;
    }

    final now = _now();
    // Create the database row first so even a crash right after Start is
    // recoverable. A storage failure must not stop the rider recording.
    try {
      await _recorder?.begin(type, now).timeout(const Duration(seconds: 5));
    } catch (_) {}
    final session = ActivitySession(type: type, weightKg: weightKg)..start(now);
    _session = session;
    _ticks = 0;
    _lastAcceptedAt = now;
    state = TrackingState(status: SessionStatus.active, type: type, startedAt: now);

    // The clock starts first and independently: whatever goes wrong with GPS
    // or the step sensor below, the stopwatch and statistics keep running.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    try {
      _listen(type);
    } catch (_) {
      state = state.copyWith(issue: TrackingIssue.unavailable);
    }
    unawaited(_startSteps());
    return true;
  }

  Future<void> _startSteps() async {
    final counter = _steps;
    if (counter == null) return;
    final available = await counter.start();
    if (!mounted || !state.isTracking) {
      await counter.stop();
      return;
    }
    if (!available) return; // no sensor or no permission: steps stay null
    state = state.copyWith(stepsAvailable: true);
    _stepSub = counter.steps.listen(updateSteps);
  }

  void _listen(ActivityType type) {
    _positions = _source.positions(type).listen(_onFix, onError: (_) {
      state = state.copyWith(issue: TrackingIssue.gpsDisabled);
    });
    _service = _source.serviceEnabledChanges().listen((enabled) {
      if (!state.isTracking) return;
      state = state.copyWith(issue: enabled ? TrackingIssue.none : TrackingIssue.gpsDisabled);
    });
  }

  void _onFix(TrackPoint point) {
    final session = _session;
    if (session == null) return;
    final verdict = session.addPoint(point);
    if (verdict == FixVerdict.accepted) {
      _recorder?.addPoint(point);
      _lastAcceptedAt = _now();
      state = state.copyWith(
        route: session.points,
        lastFix: point,
        issue: state.issue == TrackingIssue.signalLost ? TrackingIssue.none : null,
        stats: session.snapshot(_now()),
      );
    } else if (verdict == FixVerdict.stationary) {
      // Not movement, but the rider is still here: keep the marker fresh.
      _lastAcceptedAt = _now();
      state = state.copyWith(lastFix: point);
    }
  }

  void _refresh() {
    final session = _session;
    if (session == null) return;
    final now = _now();
    var issue = state.issue;
    if (session.status == SessionStatus.active &&
        issue == TrackingIssue.none &&
        _lastAcceptedAt != null &&
        now.difference(_lastAcceptedAt!) > signalLostAfter) {
      issue = TrackingIssue.signalLost;
    }
    state = state.copyWith(stats: session.snapshot(now), issue: issue);
    if (session.status == SessionStatus.active && ++_ticks % checkpointEvery == 0) {
      _recorder?.checkpoint(state.stats, RecordStatus.recording);
    }
  }

  /// Active time so far, excluding pauses. Cheap enough for the UI to read
  /// several times a second, so the on-screen stopwatch never waits for a
  /// GPS fix or a state change to move.
  Duration elapsed() => _session?.duration(_now()) ?? Duration.zero;

  void pause() {
    final session = _session;
    if (session == null || session.status != SessionStatus.active) return;
    session.pause(_now());
    _positions?.pause();
    state = state.copyWith(
      status: SessionStatus.paused,
      issue: TrackingIssue.none,
      stats: session.snapshot(_now()),
    );
    _recorder?.checkpoint(state.stats, RecordStatus.paused);
  }

  void resume() {
    final session = _session;
    if (session == null || session.status != SessionStatus.paused) return;
    final now = _now();
    session.resume(now);
    _lastAcceptedAt = now;
    _positions?.resume();
    state = state.copyWith(status: SessionStatus.active, stats: session.snapshot(now));
    _recorder?.checkpoint(state.stats, RecordStatus.recording);
  }

  /// Ends the session and keeps the final numbers and route in the state for
  /// the summary screen. Stops GPS so the battery isn't drained.
  void finish() {
    final session = _session;
    if (session == null || !state.isTracking) return;
    final now = _now();
    session.finish(now);
    _stopStreams();
    state = state.copyWith(
      status: SessionStatus.finished,
      route: session.points,
      stats: session.snapshot(now),
      issue: TrackingIssue.none,
      finishedAt: now,
    );
    _recorder?.finish(state.stats, now);
  }

  /// Keep the finished activity: it is queued for upload and the screen resets.
  Future<void> save() async {
    if (state.status != SessionStatus.finished) return;
    await _recorder?.save();
    reset();
  }

  /// Throw the finished activity away, including its stored route.
  Future<void> discard() async {
    if (state.status != SessionStatus.finished) return;
    await _recorder?.discard();
    reset();
  }

  /// Back to a blank slate after the summary is saved or discarded.
  void reset() {
    _stopStreams();
    _session = null;
    state = const TrackingState();
  }

  /// Feeds the hardware step total (Phase 4). Null when unsupported.
  void updateSteps(int? steps) {
    final session = _session;
    if (session == null) return;
    session.setSteps(steps);
    state = state.copyWith(stats: session.snapshot(_now()));
  }

  void _stopStreams() {
    _ticker?.cancel();
    _ticker = null;
    _positions?.cancel();
    _positions = null;
    _service?.cancel();
    _service = null;
    _stepSub?.cancel();
    _stepSub = null;
    _steps?.stop();
  }

  @override
  void dispose() {
    _stopStreams();
    super.dispose();
  }
}

final locationSourceProvider = Provider<LocationSource>((ref) => GeolocatorLocationSource());

/// The single active tracking session. Not auto-disposed: leaving the
/// tracking screen must not stop an activity.
final trackingControllerProvider = StateNotifierProvider<TrackingController, TrackingState>((ref) {
  return TrackingController(
    ref.watch(locationSourceProvider),
    steps: PedometerStepCounter(),
    recorder: ref.watch(activityRecorderProvider),
  );
});
