import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/features/pulse/domain/track_point.dart';
import 'package:yatrix/features/pulse/presentation/widgets/route_map.dart';

TrackPoint _p(double lat, double lng) => TrackPoint(latitude: lat, longitude: lng, timestamp: DateTime.utc(2026));

Future<List<Marker>> _markers(WidgetTester tester, Widget map) async {
  await tester.pumpWidget(MaterialApp(home: SizedBox(width: 400, height: 400, child: map)));
  await tester.pump();
  return tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
}

void main() {
  testWidgets('shows the live position even before a second route point exists', (tester) async {
    final markers = await _markers(tester, RouteMap(route: const [], current: _p(27.7, 85.3), follow: true));
    expect(markers.map((m) => m.point), contains(const LatLng(27.7, 85.3)));
  });

  testWidgets('shows the live position on a journey map that is not following', (tester) async {
    final markers = await _markers(tester, RouteMap(route: [_p(27.0, 85.0)], current: _p(27.7, 85.3)));
    expect(markers.map((m) => m.point), contains(const LatLng(27.7, 85.3)));
  });

  testWidgets('without a live position it marks the end of the route, like a summary', (tester) async {
    final markers = await _markers(tester, RouteMap(route: [_p(27.0, 85.0), _p(27.5, 85.5)]));
    // start dot + end dot
    expect(markers.map((m) => m.point), containsAll(const [LatLng(27.0, 85.0), LatLng(27.5, 85.5)]));
  });

  testWidgets('an external controller really drives the map camera', (tester) async {
    final controller = MapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: SizedBox(width: 400, height: 400, child: RouteMap(route: const [], controller: controller))));
    await tester.pump();
    controller.move(const LatLng(28.1, 84.2), 12);
    await tester.pump();
    expect(controller.camera.center.latitude, closeTo(28.1, 1e-6));
    expect(controller.camera.zoom, 12);
  });
}
