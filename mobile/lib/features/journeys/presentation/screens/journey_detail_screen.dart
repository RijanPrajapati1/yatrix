import 'dart:async';

import 'package:flutter_map/flutter_map.dart' show MapController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/location/location_service.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../pulse/domain/track_point.dart';
import '../../../pulse/presentation/providers/pulse_providers.dart';
import '../../../pulse/presentation/providers/tracking_controller.dart' show TrackingIssue;
import '../../../pulse/presentation/widgets/route_map.dart';
import '../../data/journey_repository.dart';
import '../../domain/journey.dart';
import '../../services/journey_photo_store.dart';
import '../providers/journey_providers.dart';
import '../providers/journey_tracker.dart';
import '../widgets/journey_form_sheet.dart';
import '../widgets/journey_stop_card.dart';

/// Thins a long route for drawing. A journey can hold tens of thousands of
/// points; the map only needs a shape. Always keeps the first and last point.
List<TrackPoint> sampleRoute(List<TrackPoint> points, {int max = 1500}) {
  if (points.length <= max) return points;
  final step = (points.length - 1) / (max - 1);
  return [for (var i = 0; i < max; i++) points[(i * step).round()]];
}

final journeyRouteProvider = FutureProvider.autoDispose.family<List<TrackPoint>, String>((ref, id) async {
  final repo = await ref.watch(journeyRepositoryProvider.future);
  final journey = await repo.get(id);
  if (journey == null) return const [];
  return sampleRoute(await repo.route(journey));
});

class JourneyDetailScreen extends ConsumerStatefulWidget {
  final String journeyId;
  const JourneyDetailScreen({super.key, required this.journeyId});

  @override
  ConsumerState<JourneyDetailScreen> createState() => _JourneyDetailScreenState();
}

class _JourneyDetailScreenState extends ConsumerState<JourneyDetailScreen> {
  Timer? _routeRefresh;
  final _mapController = MapController();

  /// Where the phone is when the rider taps "my location" and no recording is
  /// running (while recording, the tracker's latest fix is used instead).
  LatLng? _me;
  bool _locating = false;

  String get _id => widget.journeyId;

  @override
  void dispose() {
    _routeRefresh?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  /// Shows and centres the map on the rider's current position.
  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final tracker = ref.read(journeyTrackerProvider);
      final fix = tracker.tracking && tracker.journeyId == _id ? tracker.lastFix : null;
      LatLng? here = fix == null ? null : LatLng(fix.latitude, fix.longitude);
      if (here == null) {
        final location = await ref.read(locationServiceProvider).current();
        if (location.isApproximate) {
          _toast('Turn on location to see where you are');
          return;
        }
        here = LatLng(location.point.latitude, location.point.longitude);
      }
      if (!mounted) return;
      setState(() => _me = here);
      try {
        _mapController.move(here, 16);
      } catch (_) {
        // The map isn't on screen yet; the marker still appears.
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _refreshAll() {
    ref.invalidate(journeyListProvider);
    ref.invalidate(journeyDetailProvider(_id));
    ref.invalidate(journeyStopsProvider(_id));
    ref.invalidate(journeyRouteProvider(_id));
    ref.read(syncControllerProvider.notifier).sync();
  }

  void _toast(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<JourneyRepository> _repo() => ref.read(journeyRepositoryProvider.future);

  // ---- tracking -----------------------------------------------------------

  Future<void> _toggleTracking(Journey journey, bool tracking) async {
    final tracker = ref.read(journeyTrackerProvider.notifier);
    if (tracking) {
      await tracker.stop();
      _refreshAll();
      return;
    }
    if (ref.read(journeyTrackerProvider).tracking) {
      _toast('Another journey is already recording');
      return;
    }
    await tracker.start(journey.id, startingDistanceKm: journey.distanceKm);
  }

  Future<void> _endOrReopen(Journey journey) async {
    final repo = await _repo();
    if (!mounted) return;
    if (journey.isOpen) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('End this journey?'),
          content: const Text('Route recording stops. You can reopen it later.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep going')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('End journey')),
          ],
        ),
      );
      if (ok != true) return;
      final tracker = ref.read(journeyTrackerProvider);
      if (tracker.tracking && tracker.journeyId == journey.id) await ref.read(journeyTrackerProvider.notifier).stop();
      final fresh = await repo.get(journey.id) ?? journey;
      await repo.end(fresh);
    } else {
      final other = await repo.open();
      if (other != null) {
        _toast('End "${other.title}" before reopening this journey');
        return;
      }
      await repo.reopen(journey);
    }
    _refreshAll();
  }

  Future<void> _edit(Journey journey) async {
    final form = await showJourneyForm(context, existing: journey);
    if (form == null) return;
    final repo = (await _repo());
    await repo.edit(journey, title: form.title, description: form.description, visibility: form.visibility);
    _refreshAll();
  }

  Future<void> _delete(Journey journey) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete journey?'),
        content: Text(journey.syncStatus == SyncStatus.synced
            ? 'The route, photos and notes are removed from your account and this phone.'
            : 'The route, photos and notes are removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final tracker = ref.read(journeyTrackerProvider);
      if (tracker.tracking && tracker.journeyId == journey.id) await ref.read(journeyTrackerProvider.notifier).stop();
      await (await _repo()).delete(journey);
      ref.invalidate(journeyListProvider);
      if (mounted) context.pop();
    } on AppException catch (e) {
      _toast(e.message);
    }
  }

  // ---- stops --------------------------------------------------------------

  /// Where the rider is, or null when only the fallback city is known. A stop
  /// is never pinned to a guessed location.
  Future<LatLng?> _here() async {
    final tracker = ref.read(journeyTrackerProvider);
    final fix = tracker.tracking && tracker.journeyId == _id ? tracker.lastFix : null;
    if (fix != null) return LatLng(fix.latitude, fix.longitude);
    final location = await ref.read(locationServiceProvider).current();
    if (location.isApproximate) return null;
    return LatLng(location.point.latitude, location.point.longitude);
  }

  Future<String?> _askText({required String title, required String hint, bool multiline = false, bool required = true, String? initial}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: multiline ? 5 : 1,
          maxLength: multiline ? 4000 : 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (required && text.isEmpty) return;
              Navigator.pop(context, text);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _addNote() async {
    final text = await _askText(title: 'Add a note', hint: 'What is happening?', multiline: true);
    if (text == null) return;
    final here = await _here();
    await (await _repo()).addStop(journeyId: _id, kind: StopKind.note, text: text, lat: here?.latitude, lng: here?.longitude);
    _refreshAll();
  }

  Future<void> _addPlace() async {
    final here = await _here();
    if (here == null) {
      _toast('Turn on location to mark where you are');
      return;
    }
    final name = await _askText(title: 'Mark this place', hint: 'Name of the place');
    if (name == null) return;
    await (await _repo()).addStop(journeyId: _id, kind: StopKind.place, placeName: name, lat: here.latitude, lng: here.longitude);
    _refreshAll();
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (picked == null) return;
      final caption = await _askText(title: 'Add a caption', hint: 'Optional', required: false);
      if (caption == null) return; // cancelled
      final path = await JourneyPhotoStore().save(picked);
      final here = await _here();
      await (await _repo()).addStop(
            journeyId: _id,
            kind: StopKind.photo,
            text: caption,
            photoPath: path,
            lat: here?.latitude,
            lng: here?.longitude,
          );
      _refreshAll();
    } catch (_) {
      _toast('Could not add the photo');
    }
  }

  Future<void> _deleteStop(JourneyStop stop) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this stop?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await (await _repo()).deleteStop(stop);
      _refreshAll();
    } on AppException catch (e) {
      _toast(e.message);
    }
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // While recording, refresh the drawn route a moment after new points land.
    ref.listen<int>(journeyTrackerProvider.select((s) => s.pointCount), (_, _) {
      _routeRefresh?.cancel();
      _routeRefresh = Timer(const Duration(seconds: 2), () {
        if (mounted) ref.invalidate(journeyRouteProvider(_id));
      });
    });

    final detail = ref.watch(journeyDetailProvider(_id));
    return detail.when(
      loading: () => const Scaffold(appBar: AppAppBar(title: 'Journey'), body: LoadingWidget()),
      error: (_, _) => const Scaffold(appBar: AppAppBar(title: 'Journey'), body: Center(child: Text('Could not open this journey'))),
      data: (journey) {
        if (journey == null) {
          return const Scaffold(appBar: AppAppBar(title: 'Journey'), body: Center(child: Text('Journey not found')));
        }
        return _buildJourney(context, journey);
      },
    );
  }

  Widget _buildJourney(BuildContext context, Journey journey) {
    final theme = Theme.of(context);
    final tracker = ref.watch(journeyTrackerProvider);
    final isTracking = tracker.tracking && tracker.journeyId == journey.id;
    final stops = ref.watch(journeyStopsProvider(_id)).valueOrNull ?? const <JourneyStop>[];
    final route = ref.watch(journeyRouteProvider(_id)).valueOrNull ?? const <TrackPoint>[];
    final distance = isTracking ? tracker.distanceKm : journey.distanceKm;

    final pins = [
      for (final s in stops)
        if (s.hasLocation) MapPin(point: LatLng(s.lat!, s.lng!), icon: stopIcon(s.kind), color: theme.colorScheme.primary),
    ];

    // Group stops by calendar day, oldest first.
    final byDay = <DateTime, List<JourneyStop>>{};
    for (final s in stops) {
      final local = s.recordedAt.toLocal();
      byDay.putIfAbsent(DateTime(local.year, local.month, local.day), () => []).add(s);
    }
    final days = byDay.keys.toList()..sort();
    final startDay = DateTime(journey.startDate.toLocal().year, journey.startDate.toLocal().month, journey.startDate.toLocal().day);

    return Scaffold(
      appBar: AppAppBar(
        title: journey.title,
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'edit' ? _edit(journey) : _delete(journey),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit details')),
              PopupMenuItem(value: 'delete', child: Text('Delete journey')),
            ],
          ),
        ],
      ),
      body: ListView(padding: EdgeInsets.zero, children: [
        if (tracker.issue != TrackingIssue.none && (tracker.journeyId == journey.id || tracker.journeyId == null))
          MaterialBanner(
            leading: const Icon(Icons.gps_off),
            content: Text(_issueText(tracker.issue)),
            actions: const [SizedBox.shrink()],
          ),
        SizedBox(
          height: 260,
          child: Stack(children: [
            Positioned.fill(
              child: RouteMap(
                route: route,
                pins: pins,
                controller: _mapController,
                // Live position while recording, else wherever "my location" found the phone.
                current: isTracking
                    ? tracker.lastFix
                    : (_me == null ? null : TrackPoint(latitude: _me!.latitude, longitude: _me!.longitude, timestamp: DateTime.now())),
                follow: isTracking,
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: FloatingActionButton.small(
                heroTag: 'journey-my-location',
                tooltip: 'My location',
                onPressed: _locateMe,
                child: _locating
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(AppDimensions.spaceMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (journey.description.isNotEmpty) ...[
              Text(journey.description),
              const SizedBox(height: AppDimensions.spaceSm),
            ],
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _Stat('Day', '${journey.dayCount()}'),
              _Stat('Distance', '${distance.toStringAsFixed(1)} km'),
              _Stat('Stops', '${stops.length}'),
              _Stat('Visible to', journey.visibility.label),
            ]),
            const SizedBox(height: AppDimensions.spaceMd),
            if (journey.isOpen) ...[
              SizedBox(
                width: double.infinity,
                child: isTracking
                    ? FilledButton.tonalIcon(
                        onPressed: () => _toggleTracking(journey, true),
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause route recording'),
                      )
                    : FilledButton.icon(
                        onPressed: () => _toggleTracking(journey, false),
                        icon: const Icon(Icons.fiber_manual_record),
                        label: const Text('Record route'),
                      ),
              ),
              const SizedBox(height: AppDimensions.spaceXs),
              Text(
                isTracking
                    ? (tracker.lastFix == null
                        ? 'Getting your location… this can take a moment outdoors.'
                        : 'Recording in the background with low battery use.')
                    : 'Route recording is off. Turn it on to map where you go.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppDimensions.spaceMd),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: _addNote, icon: const Icon(Icons.sticky_note_2_outlined), label: const Text('Note'))),
                const SizedBox(width: AppDimensions.spaceXs),
                Expanded(child: OutlinedButton.icon(onPressed: _addPhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Photo'))),
                const SizedBox(width: AppDimensions.spaceXs),
                Expanded(child: OutlinedButton.icon(onPressed: _addPlace, icon: const Icon(Icons.place_outlined), label: const Text('Place'))),
              ]),
            ],
            const SizedBox(height: AppDimensions.spaceSm),
            TextButton.icon(
              onPressed: () => _endOrReopen(journey),
              icon: Icon(journey.isOpen ? Icons.flag_outlined : Icons.replay),
              label: Text(journey.isOpen ? 'End journey' : 'Reopen journey'),
            ),
            const SizedBox(height: AppDimensions.spaceSm),
            if (stops.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppDimensions.spaceLg),
                child: Center(
                  child: Text(
                    journey.isOpen ? 'Add notes, photos and places as you go.' : 'No stops were added to this journey.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            for (final day in days) ...[
              Padding(
                padding: const EdgeInsets.only(top: AppDimensions.spaceMd, bottom: AppDimensions.spaceXs),
                child: Text(
                  'Day ${day.difference(startDay).inDays + 1} · ${DateFormat('EEE d MMM').format(day)}',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              for (final stop in byDay[day]!) ...[
                JourneyStopCard(stop: stop, onDelete: () => _deleteStop(stop)),
                const SizedBox(height: AppDimensions.spaceXs),
              ],
            ],
          ]),
        ),
      ]),
    );
  }

  static String _issueText(TrackingIssue issue) => switch (issue) {
        TrackingIssue.permissionDenied => 'Location permission is needed to record your route.',
        TrackingIssue.permissionDeniedForever => 'Location permission is blocked. Enable it in app settings.',
        TrackingIssue.gpsDisabled => 'GPS is off. Turn on location to keep recording.',
        TrackingIssue.unavailable => 'Location is not available on this device. Use an Android or iOS phone to record a route.',
        TrackingIssue.signalLost => 'Weak GPS signal. Move to an open area; recording continues.',
        _ => 'Weak GPS signal.',
      };
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
      Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    ]);
  }
}
