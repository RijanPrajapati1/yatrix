import 'dart:async';

import 'package:flutter_map/flutter_map.dart' show MapController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/location/location_service.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/status_pill.dart';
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
import '../widgets/text_prompt_dialog.dart';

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
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _danger(context)),
            child: const Text('Delete'),
          ),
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

  Future<void> _addNote() async {
    final text = await showTextPrompt(context, title: 'Add a note', hint: 'What is happening?', multiline: true, requiredField: 'A note');
    if (text == null || !mounted) return;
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
    if (!mounted) return;
    final name = await showTextPrompt(context, title: 'Mark this place', hint: 'Name of the place', requiredField: 'A place name');
    if (name == null || !mounted) return;
    await (await _repo()).addStop(journeyId: _id, kind: StopKind.place, placeName: name, lat: here.latitude, lng: here.longitude);
    _refreshAll();
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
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
      if (!mounted) return;
      final caption = await showTextPrompt(context, title: 'Add a caption', hint: 'Optional', required: false);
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
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _danger(context)),
            child: const Text('Delete'),
          ),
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
      loading: () => const BrandScaffold(title: 'Journey', tuck: false, body: LoadingWidget()),
      error: (_, _) => const BrandScaffold(
        title: 'Journey',
        tuck: false,
        body: _Message(icon: Icons.cloud_off_rounded, text: 'Could not open this journey'),
      ),
      data: (journey) {
        if (journey == null) {
          return const BrandScaffold(
            title: 'Journey',
            tuck: false,
            body: _Message(icon: Icons.explore_off_outlined, text: 'Journey not found'),
          );
        }
        return _buildJourney(context, journey);
      },
    );
  }

  Widget _buildJourney(BuildContext context, Journey journey) {
    final tokens = context.appColors;
    final tracker = ref.watch(journeyTrackerProvider);
    final isTracking = tracker.tracking && tracker.journeyId == journey.id;
    final stops = ref.watch(journeyStopsProvider(_id)).valueOrNull ?? const <JourneyStop>[];
    final route = ref.watch(journeyRouteProvider(_id)).valueOrNull ?? const <TrackPoint>[];
    final distance = isTracking ? tracker.distanceKm : journey.distanceKm;
    final top = MediaQuery.paddingOf(context).top;

    final pins = [
      for (final s in stops)
        if (s.hasLocation) MapPin(point: LatLng(s.lat!, s.lng!), icon: stopIcon(s.kind), color: stopColor(s.kind)),
    ];

    // Group stops by calendar day, oldest first.
    final byDay = <DateTime, List<JourneyStop>>{};
    for (final s in stops) {
      final local = s.recordedAt.toLocal();
      byDay.putIfAbsent(DateTime(local.year, local.month, local.day), () => []).add(s);
    }
    final days = byDay.keys.toList()..sort();
    final startDay = DateTime(journey.startDate.toLocal().year, journey.startDate.toLocal().month, journey.startDate.toLocal().day);
    final dayCount = journey.dayCount();
    final started = DateFormat('EEE d MMM').format(journey.startDate.toLocal());
    final dates = journey.isOpen
        ? 'Started $started'
        : '$started – ${DateFormat('EEE d MMM').format(journey.endDate!.toLocal())}';

    return Scaffold(
      backgroundColor: tokens.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          ListView(padding: EdgeInsets.zero, children: [
            // The route map is the header; the page slides up over its foot.
            SizedBox(
              height: top + _mapHeight,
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
                    controlsPadding: const EdgeInsets.fromLTRB(12, 12, 12, _sheetOverlap + 12),
                  ),
                ),
                // Keeps the status bar and the glass buttons legible on light map tiles.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: top + 72,
                  child: const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x66000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -_sheetOverlap),
              child: Container(
                decoration: BoxDecoration(
                  color: tokens.background,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          journey.title,
                          style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 25, letterSpacing: -0.6),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$dates · Visible to ${journey.visibility.label.toLowerCase()}',
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: journey.isOpen
                          ? const StatusPill(label: 'In progress', tone: PillTone.teal, height: 28)
                          : const StatusPill(label: 'Ended', tone: PillTone.warning, height: 28),
                    ),
                  ]),
                  if (journey.description.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(journey.description, style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.5)),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _Stat(label: journey.isOpen || dayCount == 1 ? 'Day' : 'Days', value: '$dayCount')),
                    const SizedBox(width: 10),
                    Expanded(child: _Stat(label: 'Distance', value: '${distance.toStringAsFixed(1)} km')),
                    const SizedBox(width: 10),
                    Expanded(child: _Stat(label: 'Stops', value: '${stops.length}')),
                  ]),
                  if (tracker.issue != TrackingIssue.none && (tracker.journeyId == journey.id || tracker.journeyId == null)) ...[
                    const SizedBox(height: 12),
                    _IssueBanner(text: _issueText(tracker.issue)),
                  ],
                  if (journey.isOpen) ...[
                    const SizedBox(height: 12),
                    _RecordCard(
                      recording: isTracking,
                      status: isTracking
                          ? (tracker.lastFix == null
                              ? 'Getting your location… this can take a moment outdoors.'
                              : 'Recording in the background with low battery use.')
                          : 'Route recording is off. Turn it on to map where you go.',
                      onToggle: () => _toggleTracking(journey, isTracking),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _AddStopTile(kind: StopKind.note, label: 'Note', onTap: _addNote)),
                      const SizedBox(width: 10),
                      Expanded(child: _AddStopTile(kind: StopKind.photo, label: 'Photo', onTap: _addPhoto)),
                      const SizedBox(width: 10),
                      Expanded(child: _AddStopTile(kind: StopKind.place, label: 'Place', onTap: _addPlace)),
                    ]),
                  ],
                  const SizedBox(height: 24),
                  Text('Stops', style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800)),
                  if (stops.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: tokens.border, width: 1.5),
                      ),
                      child: Column(children: [
                        Icon(Icons.add_location_alt_outlined, color: tokens.textMuted, size: 26),
                        const SizedBox(height: 8),
                        Text(
                          journey.isOpen ? 'Add notes, photos and places as you go.' : 'No stops were added to this journey.',
                          style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      ]),
                    )
                  else
                    _Timeline(children: [
                      for (final day in days) ...[
                        _TimelineEntry(
                          dot: AppColors.accent,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 8),
                            child: Text(
                              'Day ${day.difference(startDay).inDays + 1} · ${DateFormat('EEE d MMM').format(day)}',
                              style: AppTextStyles.labelSm.copyWith(
                                color: tokens.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ),
                        for (final stop in byDay[day]!)
                          _TimelineEntry(
                            dot: stopColor(stop.kind),
                            dotTop: 26,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JourneyStopCard(stop: stop, onDelete: () => _deleteStop(stop)),
                            ),
                          ),
                      ],
                    ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _edit(journey),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit details'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: journey.isOpen
                          ? OutlinedButton.icon(
                              onPressed: () => _endOrReopen(journey),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                foregroundColor: _danger(context),
                                side: BorderSide(color: _danger(context).withValues(alpha: 0.55), width: 1.2),
                              ),
                              icon: const Icon(Icons.flag_outlined, size: 18),
                              label: const Text('End journey'),
                            )
                          : FilledButton.tonalIcon(
                              onPressed: () => _endOrReopen(journey),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                backgroundColor: tokens.primaryLight,
                                foregroundColor: Theme.of(context).brightness == Brightness.dark ? AppColors.primaryBright : AppColors.primaryDark,
                              ),
                              icon: const Icon(Icons.replay_rounded, size: 18),
                              label: const Text('Reopen journey'),
                            ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => _delete(journey),
                    style: TextButton.styleFrom(foregroundColor: _danger(context), minimumSize: const Size(0, 48)),
                    child: const Text('Delete journey'),
                  ),
                  SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
                ]),
              ),
            ),
          ]),
          // Clear app bar over the map: glass buttons, no title.
          Positioned(
            top: top + 6,
            left: 12,
            right: 12,
            child: Row(children: [
              GlassIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              _locating
                  ? const _GlassSpinner()
                  : GlassIconButton(icon: Icons.my_location_rounded, tooltip: 'My location', onPressed: _locateMe),
              const SizedBox(width: 8),
              GlassIconButton(icon: Icons.edit_outlined, tooltip: 'Edit journey', onPressed: () => _edit(journey)),
            ]),
          ),
        ]),
      ),
    );
  }

  static const double _mapHeight = 236;
  static const double _sheetOverlap = 24;

  static Color _danger(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? AppColors.error : AppColors.errorDark;

  static String _issueText(TrackingIssue issue) => switch (issue) {
        TrackingIssue.permissionDenied => 'Location permission is needed to record your route.',
        TrackingIssue.permissionDeniedForever => 'Location permission is blocked. Enable it in app settings.',
        TrackingIssue.gpsDisabled => 'GPS is off. Turn on location to keep recording.',
        TrackingIssue.unavailable => 'Location is not available on this device. Use an Android or iOS phone to record a route.',
        TrackingIssue.signalLost => 'Weak GPS signal. Move to an open area; recording continues.',
        _ => 'Weak GPS signal.',
      };
}

/// Big number over a small label, on a white card.
class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: AppTextStyles.titleLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800, letterSpacing: -0.4),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// The route-recording switch: the whole card toggles it.
class _RecordCard extends StatelessWidget {
  final bool recording;
  final String status;
  final VoidCallback onToggle;

  const _RecordCard({required this.recording, required this.status, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = recording ? Color.alphaBlend(AppColors.accent.withValues(alpha: isDark ? 0.14 : 0.06), tokens.surface) : tokens.surface;
    return Card(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: recording ? AppColors.accent.withValues(alpha: 0.4) : tokens.border.withValues(alpha: isDark ? 1 : 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: recording ? AppColors.accent : tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.my_location_rounded, size: 20, color: recording ? Colors.white : tokens.textMuted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Record route', style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(status, style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5, fontWeight: FontWeight.w500)),
                ]),
              ),
              const SizedBox(width: 6),
              Switch(value: recording, onChanged: (_) => onToggle()),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A square card that adds a note, photo or place to the journey.
class _AddStopTile extends StatelessWidget {
  final StopKind kind;
  final String label;
  final VoidCallback onTap;

  const _AddStopTile({required this.kind, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 80,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: stopTint(context, kind), borderRadius: BorderRadius.circular(11)),
              child: Icon(stopIcon(kind), size: 19, color: stopIconColor(context, kind)),
            ),
            const SizedBox(height: 6),
            Text(label, style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 13, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}

/// Amber card for GPS problems while recording.
class _IssueBanner extends StatelessWidget {
  final String text;
  const _IssueBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Color.lerp(AppColors.warningDark, Colors.white, 0.6)! : const Color(0xFF6E3A07);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.warningDark.withValues(alpha: 0.24) : AppColors.warningLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.gps_off_rounded, size: 20, color: isDark ? fg : AppColors.warningDark),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTextStyles.bodyMd.copyWith(color: fg, fontSize: 13.5, height: 1.45))),
      ]),
    );
  }
}

/// A vertical rail down the left of the stops, fading out towards the end.
class _Timeline extends StatelessWidget {
  final List<Widget> children;
  const _Timeline({required this.children});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned(
        left: 7,
        top: 16,
        bottom: 16,
        width: 2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.accent, AppColors.accent.withValues(alpha: 0.15)],
            ),
          ),
        ),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ]);
  }
}

class _TimelineEntry extends StatelessWidget {
  final Color dot;
  final double dotTop;
  final Widget child;

  const _TimelineEntry({required this.dot, required this.child, this.dotTop = 14});

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      Padding(padding: const EdgeInsets.only(left: 24), child: child),
      Positioned(
        left: 1,
        top: dotTop,
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: dot,
            shape: BoxShape.circle,
            border: Border.all(color: context.appColors.background, width: 3),
          ),
        ),
      ),
    ]);
  }
}

/// The "my location" glass button while the phone is being located.
class _GlassSpinner extends StatelessWidget {
  const _GlassSpinner();

  @override
  Widget build(BuildContext context) => const Stack(alignment: Alignment.center, children: [
        GlassIconButton(icon: Icons.my_location_rounded, tooltip: 'Finding your location', iconColor: Colors.transparent, onPressed: null),
        IgnorePointer(
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
        ),
      ]);
}

/// A quiet message where the journey cannot be shown.
class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Message({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        StateTile(icon: icon, color: tokens.textMuted, background: tokens.surface),
        const SizedBox(height: 16),
        Text(text, style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
