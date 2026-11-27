/// A read-only snapshot of an activity's numbers at one moment.
class ActivityStats {
  /// Total distance in kilometres.
  final double distanceKm;

  /// Time actually spent moving or active, excluding paused time.
  final Duration duration;

  /// Speed over the last few seconds, km/h.
  final double currentSpeedKmh;
  final double averageSpeedKmh;
  final double maxSpeedKmh;

  /// Minutes per kilometre, null while standing still or before any distance.
  final double? currentPaceMinKm;
  final double? averagePaceMinKm;

  /// Metres climbed (descents are not subtracted).
  final double elevationGainM;

  /// Estimated, never measured. Based on MET, speed and body weight.
  final double caloriesEstimated;

  /// Counted by the hardware step sensor; null when the device has none.
  final int? steps;

  const ActivityStats({
    this.distanceKm = 0,
    this.duration = Duration.zero,
    this.currentSpeedKmh = 0,
    this.averageSpeedKmh = 0,
    this.maxSpeedKmh = 0,
    this.currentPaceMinKm,
    this.averagePaceMinKm,
    this.elevationGainM = 0,
    this.caloriesEstimated = 0,
    this.steps,
  });

  static const empty = ActivityStats();

  /// "5:32" for 5.53 min/km, "--:--" when unknown.
  static String formatPace(double? minPerKm) {
    if (minPerKm == null || minPerKm.isNaN || minPerKm.isInfinite || minPerKm > 99) return '--:--';
    var minutes = minPerKm.floor();
    var seconds = ((minPerKm - minutes) * 60).round();
    if (seconds == 60) {
      minutes += 1;
      seconds = 0;
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// "1:05:09" or "12:30".
  static String formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '${d.inMinutes}:$s';
  }
}
