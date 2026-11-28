import '../data/activity_repository.dart';
import '../domain/activity_record.dart';
import '../domain/activity_stats.dart';
import '../domain/activity_type.dart';
import '../domain/track_point.dart';

/// Writes a live recording to the database in small batches. Points are
/// buffered and flushed every [flushEvery] points or on [flush], so the
/// database isn't hit on every GPS fix (battery) yet at most a few seconds of
/// route can be lost if the app is killed.
class ActivityRecorder {
  static const flushEvery = 10;

  /// Resolved lazily: the database opens asynchronously on first use.
  final Future<ActivityRepository> Function() _repository;
  final List<TrackPoint> _buffer = [];
  String? _activityId;
  Future<void> _chain = Future.value();

  ActivityRecorder(this._repository);

  String? get activityId => _activityId;

  Future<void> begin(ActivityType type, DateTime start) async {
    final record = await (await _repository()).beginRecording(type, start);
    _activityId = record.id;
  }

  void addPoint(TrackPoint point) {
    _buffer.add(point);
    if (_buffer.length >= flushEvery) _enqueue(_flushNow);
  }

  /// Saves buffered points and the current numbers. Safe to call often.
  Future<void> checkpoint(ActivityStats stats, RecordStatus status) {
    final id = _activityId;
    if (id == null) return Future.value();
    _enqueue(() async {
      await _flushNow();
      await (await _repository()).checkpoint(id, stats, status);
    });
    return _chain;
  }

  Future<void> finish(ActivityStats stats, DateTime end) {
    final id = _activityId;
    if (id == null) return Future.value();
    _enqueue(() async {
      await _flushNow();
      await (await _repository()).finishRecording(id, stats, end);
    });
    return _chain;
  }

  /// The rider chose Save: queue it for upload and stop tracking it here.
  Future<void> save() async {
    final id = _activityId;
    if (id == null) return;
    await _chain;
    await (await _repository()).save(id);
    detach();
  }

  /// The rider chose Discard: delete the draft and its points.
  Future<void> discard() async {
    final id = _activityId;
    if (id == null) return;
    await _chain;
    await (await _repository()).discardDraft(id);
    detach();
  }

  /// Forget the current activity (after save or discard).
  void detach() {
    _activityId = null;
    _buffer.clear();
  }

  // Writes run strictly one after another so a checkpoint never overtakes
  // the point batch before it.
  void _enqueue(Future<void> Function() job) {
    _chain = _chain.then((_) => job()).catchError((Object _) {});
  }

  Future<void> _flushNow() async {
    final id = _activityId;
    if (id == null || _buffer.isEmpty) return;
    final batch = List<TrackPoint>.of(_buffer);
    _buffer.clear();
    await (await _repository()).appendPoints(id, batch);
  }
}
