import 'package:geolocator/geolocator.dart' hide ActivityType;

import '../domain/activity_type.dart';
import '../domain/track_point.dart';

/// Whether GPS tracking can start right now, and if not, why.
enum LocationReadiness { ready, serviceDisabled, permissionDenied, permissionDeniedForever }

/// Where GPS fixes come from. An interface so the tracking logic can be
/// tested without a device, and so the platform-specific parts (Android
/// foreground service, future iOS background modes) stay in one place.
abstract class LocationSource {
  /// Checks location services and permission, asking for permission when it
  /// can still be asked for.
  Future<LocationReadiness> ensureReady();

  /// Continuous fixes for [type]. Collection is independent of any map.
  Stream<TrackPoint> positions(ActivityType type);

  /// Emits whenever the device's location switch is turned on or off.
  Stream<bool> serviceEnabledChanges();

  /// Opens the OS screen where the user can turn location back on.
  Future<void> openLocationSettings();

  /// Opens this app's permission page (needed once permission is permanently denied).
  Future<void> openAppSettings();
}

/// [LocationSource] backed by the `geolocator` plugin.
class GeolocatorLocationSource implements LocationSource {
  @override
  Future<LocationReadiness> ensureReady() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationReadiness.serviceDisabled;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        return LocationReadiness.permissionDenied;
      case LocationPermission.deniedForever:
        return LocationReadiness.permissionDeniedForever;
      case LocationPermission.whileInUse:
      case LocationPermission.always:
      case LocationPermission.unableToDetermine:
        return LocationReadiness.ready;
    }
  }

  @override
  Stream<TrackPoint> positions(ActivityType type) {
    // A small distance filter saves battery while standing still; the GPS
    // filter downstream does the real accuracy work.
    final settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: type == ActivityType.cycling ? 5 : 2,
    );
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => TrackPoint(
        latitude: p.latitude,
        longitude: p.longitude,
        altitude: p.altitude,
        accuracy: p.accuracy,
        speed: p.speed,
        heading: p.heading,
        timestamp: p.timestamp,
      ),
    );
  }

  @override
  Stream<bool> serviceEnabledChanges() =>
      Geolocator.getServiceStatusStream().map((s) => s == ServiceStatus.enabled);

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();
}
