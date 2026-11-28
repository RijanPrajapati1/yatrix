import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/geo.dart';
import '../../../pulse/domain/track_point.dart';
import '../../../pulse/presentation/providers/tracking_controller.dart' show TrackingIssue, locationSourceProvider;
import '../../../pulse/services/location_source.dart';
import '../../data/journey_repository.dart';
import 'journey_providers.dart';

class JourneyTrackingState {
  final String? journeyId;
  final bool tracking;
  final TrackPoint? lastFix;
  final double distanceKm;
  final int pointCount;
  final TrackingIssue issue;

  const JourneyTrackingState({
    this.journeyId,
    this.tracking = false,
    this.lastFix,
    this.distanceKm = 0,
    this.pointCount = 0,
    this.issue = TrackingIssue.none,
  });

  JourneyTrackingState copyWith({
    String? journeyId,
    bool? tracking,
    TrackPoint? lastFix,
    double? distanceKm,
    int? pointCount,
    TrackingIssue? issue,
  }) =>
      JourneyTrackingState(
        journeyId: journeyId ?? this.journeyId,
        tracking: tracking ?? this.tracking,
        lastFix: lastFix ?? this.lastFix,
        distanceKm: distanceKm ?? this.distanceKm,
        pointCount: pointCount ?? this.pointCount,
        issue: issue ?? this.issue,
      );
}

/// Records the route of the open journey in the background with very little
/// battery: balanced GPS accuracy, a point at most every ~30 m, and database
/// writes in batches. Starting it is always the rider's choice; it never
/// resumes by itself after the app is killed.
class JourneyTracker extends StateNotifier<JourneyTrackingState> {
  /// Fixes worse than this (metres) are ignored.
  static const maxAccuracyM = 150.0;

  /// A new point must be at least this far (m) from the previous one, so
  /// standing still at a hotel doesn't fill the database with noise.
  static const minMoveM = 30.0;

  /// Implied speeds above this (m/s, ~1260 km/h) can only be a GPS glitch.
  /// Flights are allowed on purpose: journeys cross continents.
  static const maxSpeedMs = 350.0;

  static const flushEvery = 5;

  final LocationSource _source;
  final Future<JourneyRepository> Function() _repository;

  JourneyTracker(this._source, this._repository) : super(const JourneyTrackingState());

  StreamSubscription<TrackPoint>? _positions;
  StreamSubscription<bool>? _service;
  final List<TrackPoint> _buffer = [];
  TrackPoint? _anchor;
  double _distanceKm = 0;
  Future<void> _chain = Future.value();
  bool _starting = false;

  /// Begins recording for [journeyId]. [startingDistanceKm] continues the
  /// journey's existing total. Returns false (with an issue set) if location
  /// isn't usable. Only one journey records at a time.
  Future<bool> start(String journeyId, {double startingDistanceKm = 0}) async {
    if (state.tracking || _starting) return false;
    _starting = true;
    try {
      LocationReadiness readiness;
      try {
        readiness = await _source.ensureReady().timeout(const Duration(seconds: 15));
      } catch (_) {
        state = state.copyWith(issue: TrackingIssue.unavailable);
        return false;
      }
      if (readiness != LocationReadiness.ready) {
        state = state.copyWith(
          issue: switch (readiness) {
            LocationReadiness.serviceDisabled => TrackingIssue.gpsDisabled,
            LocationReadiness.permissionDenied => TrackingIssue.permissionDenied,
            _ => TrackingIssue.permissionDeniedForever,
          },
        );
        return false;
      }
      _distanceKm = startingDistanceKm;
      _anchor = null;
      state = JourneyTrackingState(journeyId: journeyId, tracking: true, distanceKm: startingDistanceKm);
      try {
        _positions = _source.journeyPositions().listen(_onFix, onError: (_) {
          state = state.copyWith(issue: TrackingIssue.gpsDisabled);
        });
        _service = _source.serviceEnabledChanges().listen((enabled) {
          if (state.tracking) state = state.copyWith(issue: enabled ? TrackingIssue.none : TrackingIssue.gpsDisabled);
        });
      } catch (_) {
        await stop();
        state = state.copyWith(issue: TrackingIssue.unavailable);
        return false;
      }
      return true;
    } finally {
      _starting = false;
    }
  }

  void _onFix(TrackPoint p) {
    final id = state.journeyId;
    if (id == null || !state.tracking) return;
    if (p.accuracy > maxAccuracyM) {
      // Not usable for the route, but don't fail silently: tell the rider.
      if (state.issue == TrackingIssue.none) state = state.copyWith(issue: TrackingIssue.signalLost);
      return;
    }

    final anchor = _anchor;
    if (anchor != null) {
      final seconds = p.timestamp.difference(anchor.timestamp).inMilliseconds / 1000;
      if (seconds <= 0) return;
      final meters = distanceKm(GeoPoint(anchor.latitude, anchor.longitude), GeoPoint(p.latitude, p.longitude)) * 1000;
      if (meters / seconds > maxSpeedMs) return;
      if (meters < minMoveM) {
        state = state.copyWith(lastFix: p); // keep the "you are here" marker fresh
        return;
      }
      _distanceKm += meters / 1000;
    }
    _anchor = p;
    _buffer.add(p);
    state = state.copyWith(lastFix: p, distanceKm: _distanceKm, pointCount: state.pointCount + 1, issue: TrackingIssue.none);
    if (_buffer.length >= flushEvery) _enqueueFlush(id);
  }

  void _enqueueFlush(String id) {
    final batch = List<TrackPoint>.of(_buffer);
    _buffer.clear();
    final total = _distanceKm;
    _chain = _chain.then((_) async {
      await (await _repository()).recordRoute(id, batch, distanceKm: total);
    }).catchError((Object _) {});
  }

  /// Stops recording and writes anything still buffered.
  Future<void> stop() async {
    final id = state.journeyId;
    await _positions?.cancel();
    _positions = null;
    await _service?.cancel();
    _service = null;
    if (id != null && _buffer.isNotEmpty) _enqueueFlush(id);
    await _chain;
    if (mounted) state = JourneyTrackingState(journeyId: id, distanceKm: _distanceKm, pointCount: state.pointCount);
  }

  @override
  void dispose() {
    _positions?.cancel();
    _service?.cancel();
    super.dispose();
  }
}

final journeyTrackerProvider = StateNotifierProvider<JourneyTracker, JourneyTrackingState>((ref) {
  return JourneyTracker(ref.watch(locationSourceProvider), () => ref.read(journeyRepositoryProvider.future));
});
