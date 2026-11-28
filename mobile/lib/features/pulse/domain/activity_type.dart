/// What the rider is doing. Each type carries the tuning the GPS filter and
/// calorie estimate need, so adding a type (hiking, swimming...) is one enum
/// value and nothing else.
enum ActivityType {
  walking(
    label: 'Walking',
    maxSpeedMs: 5, // ~18 km/h: anything faster is a GPS jump, not a walker
    paceBased: true,
  ),
  running(
    label: 'Running',
    maxSpeedMs: 12, // ~43 km/h
    paceBased: true,
  ),
  cycling(
    label: 'Cycling',
    maxSpeedMs: 25, // ~90 km/h (fast descents)
    paceBased: false,
  );

  const ActivityType({required this.label, required this.maxSpeedMs, required this.paceBased});

  final String label;

  /// Fastest speed (m/s) a real person on this activity can sustain. Fixes
  /// that imply more are treated as GPS jumps.
  final double maxSpeedMs;

  /// Whether the headline number is pace (min/km) rather than speed (km/h).
  final bool paceBased;

  static ActivityType fromName(String? name) =>
      ActivityType.values.firstWhere((t) => t.name == name, orElse: () => ActivityType.walking);

  /// MET (metabolic equivalent) for the given speed in km/h, from the
  /// Compendium of Physical Activities. Used only for the calorie *estimate*.
  double metFor(double speedKmh) {
    switch (this) {
      case ActivityType.walking:
        if (speedKmh < 3.2) return 2.8;
        if (speedKmh < 4.8) return 3.5;
        if (speedKmh < 6.4) return 4.3;
        return 5.0;
      case ActivityType.running:
        if (speedKmh < 8) return 8.3;
        if (speedKmh < 10) return 9.8;
        if (speedKmh < 12) return 11.0;
        if (speedKmh < 14) return 11.8;
        return 12.8;
      case ActivityType.cycling:
        if (speedKmh < 16) return 6.8;
        if (speedKmh < 20) return 8.0;
        if (speedKmh < 25) return 10.0;
        return 12.0;
    }
  }
}
