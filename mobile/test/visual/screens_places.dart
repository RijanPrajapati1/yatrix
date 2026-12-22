import 'screens.dart';
import 'screens_places_explore.dart';
import 'screens_places_journeys.dart';
import 'screens_places_pulse.dart';

/// Screenshots for this feature group; see screenshots_test.dart.
/// Places (`place_`), Pulse (`pulse_`) and Journeys (`journey_`) each keep
/// their entries in their own file.
final placesScreens = <String, ShotSpec>{
  ...exploreShots,
  ...pulseShots,
  ...journeyShots,
};
