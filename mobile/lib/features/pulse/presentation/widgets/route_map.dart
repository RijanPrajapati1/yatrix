import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../domain/track_point.dart';

/// A labelled marker drawn on top of the route (a journey stop, for example).
class MapPin {
  final LatLng point;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const MapPin({required this.point, required this.icon, required this.color, this.onTap});
}

/// Draws a recorded route. Purely a display: it never collects GPS or
/// calculates anything, and it works with no connection (tiles simply stay
/// blank while the route line still draws).
///
/// While [follow] is true the camera tracks [current]. If the rider drags or
/// zooms the map it stops following (so it never fights their finger) and a
/// "recenter" button appears.
class RouteMap extends StatefulWidget {
  final List<TrackPoint> route;
  final TrackPoint? current;

  /// Centre used before any location is known.
  final LatLng fallbackCenter;

  /// Keep the camera on [current] (live tracking). When false the camera fits
  /// the whole route once (summary / detail).
  final bool follow;

  /// Extra markers, e.g. stops along a journey.
  final List<MapPin> pins;

  /// Lets the parent move the camera (a "my location" button, for example).
  /// When null the map owns its own controller.
  final MapController? controller;

  /// Space between the map edge and its own controls (the recenter button),
  /// for maps partly covered by a panel.
  final EdgeInsets controlsPadding;

  const RouteMap({
    super.key,
    required this.route,
    this.current,
    this.follow = false,
    this.pins = const [],
    this.controller,
    this.fallbackCenter = const LatLng(27.7154, 85.3123),
    this.controlsPadding = const EdgeInsets.all(12),
  });

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _ownController = MapController();
  MapController get _controller => widget.controller ?? _ownController;
  bool _following = true;
  bool _ready = false;

  /// Set once the rider drags or zooms, so a route refresh never yanks the
  /// camera away from where they are looking.
  bool _userMoved = false;

  static LatLng _ll(TrackPoint p) => LatLng(p.latitude, p.longitude);

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    final current = widget.current;
    if (_ready && widget.follow && _following && current != null && current != old.current) {
      _controller.move(_ll(current), _controller.camera.zoom);
    }
    // The route and stops usually arrive after the map is already on screen,
    // so frame them again when they change (unless the rider has moved the map).
    if (_ready &&
        !widget.follow &&
        !_userMoved &&
        (old.route.length != widget.route.length || old.pins.length != widget.pins.length)) {
      _fitAll();
    }
  }

  void _fitAll() {
    final all = [...widget.route.map(_ll), ...widget.pins.map((p) => p.point)];
    if (all.length > 1) {
      _controller.fitCamera(CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.all(36)));
    } else if (all.length == 1) {
      _controller.move(all.first, 14);
    }
  }

  void _onReady() {
    _ready = true;
    if (widget.follow) {
      final current = widget.current;
      if (current != null) _controller.move(_ll(current), 17);
    } else {
      _fitAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final current = widget.current ?? (route.isNotEmpty ? route.last : null);
    final center = current != null ? _ll(current) : widget.fallbackCenter;

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 16,
            onMapReady: _onReady,
            onPositionChanged: (camera, hasGesture) {
              if (!hasGesture) return;
              _userMoved = true;
              if (_following && widget.follow) setState(() => _following = false);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'yatrix.mobile.com',
            ),
            if (route.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route.map(_ll).toList(),
                    strokeWidth: 5,
                    color: AppColors.accent,
                    borderStrokeWidth: 2.5,
                    borderColor: Colors.white,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final pin in widget.pins)
                  Marker(
                    point: pin.point,
                    width: 34,
                    height: 34,
                    child: GestureDetector(
                      onTap: pin.onTap,
                      child: Container(
                        decoration: BoxDecoration(
                          color: pin.color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
                        ),
                        child: Icon(pin.icon, size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                if (route.isNotEmpty)
                  Marker(
                    point: _ll(route.first),
                    width: 22,
                    height: 22,
                    child: const _Dot(color: AppColors.success),
                  ),
                // The rider's live position (blue) whenever one is known, even
                // before a second route point exists. Otherwise the route's end.
                if (widget.current != null)
                  Marker(
                    point: _ll(widget.current!),
                    width: 26,
                    height: 26,
                    child: const _Dot(color: AppColors.mapUserDot),
                  )
                else if (current != null && route.length > 1)
                  Marker(
                    point: _ll(current),
                    width: 26,
                    height: 26,
                    child: const _Dot(color: AppColors.error),
                  ),
              ],
            ),
          ],
        ),
        if (widget.follow && !_following)
          Positioned(
            right: widget.controlsPadding.right,
            bottom: widget.controlsPadding.bottom,
            child: FloatingActionButton.small(
              heroTag: 'recenter',
              tooltip: 'Recenter',
              backgroundColor: context.appColors.surface,
              foregroundColor:
                  Theme.of(context).brightness == Brightness.dark ? AppColors.primaryBright : AppColors.primary,
              onPressed: () {
                setState(() => _following = true);
                final c = widget.current;
                if (c != null) _controller.move(_ll(c), _controller.camera.zoom);
              },
              child: const Icon(Icons.my_location),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _ownController.dispose();
    super.dispose();
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
        ),
      );
}
