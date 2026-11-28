import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/location/location_service.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../domain/activity_session.dart';
import '../../domain/activity_stats.dart';
import '../../domain/activity_type.dart';
import '../providers/pulse_providers.dart';
import '../providers/tracking_controller.dart';
import '../widgets/activity_summary_view.dart';
import '../widgets/route_map.dart';
import 'package:go_router/go_router.dart';

/// Pick an activity, record it live, then review and save it.
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  ActivityType _selected = ActivityType.running;
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await ref.read(trackingControllerProvider.notifier).start(_selected);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmFinish() async {
    final controller = ref.read(trackingControllerProvider.notifier);
    final finish = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finish activity?'),
        content: const Text('Tracking will stop and you can review and save it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Finish')),
        ],
      ),
    );
    if (finish == true) controller.finish();
  }

  Future<void> _save() async {
    await ref.read(trackingControllerProvider.notifier).save();
    ref.invalidate(activityHistoryProvider);
    // Upload now if there is a connection; otherwise it waits in the queue.
    ref.read(syncControllerProvider.notifier).sync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Activity saved')));
      context.pop();
    }
  }

  Future<void> _discard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard activity?'),
        content: const Text('The route and statistics will be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Discard')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(trackingControllerProvider.notifier).discard();
    ref.invalidate(activityHistoryProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackingControllerProvider);
    final location = ref.watch(currentLocationProvider).valueOrNull;
    final fallback = location != null
        ? LatLng(location.point.latitude, location.point.longitude)
        : const LatLng(27.7154, 85.3123);

    if (state.status == SessionStatus.finished) {
      return Scaffold(
        appBar: const AppAppBar(title: 'Activity summary', showBackButton: false),
        body: Column(children: [
          Expanded(
            child: ActivitySummaryView(
              type: state.type,
              startTime: state.startedAt ?? DateTime.now(),
              stats: state.stats,
              route: state.route,
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(AppDimensions.spaceMd),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: _discard, child: const Text('Discard'))),
              const SizedBox(width: AppDimensions.spaceSm),
              Expanded(flex: 2, child: FilledButton(onPressed: _save, child: const Text('Save activity'))),
            ]),
          ),
        ]),
      );
    }

    final tracking = state.isTracking;
    return PopScope(
      // Leaving mid-activity is fine (it keeps recording), but say so.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && tracking) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Still recording in the background')),
          );
        }
      },
      child: Scaffold(
        appBar: AppAppBar(title: tracking ? state.type.label : 'Record activity'),
        body: Column(children: [
          _IssueBanner(state: state),
          Expanded(
            flex: 5,
            child: RouteMap(
              route: state.route,
              current: state.lastFix,
              follow: true,
              fallbackCenter: fallback,
            ),
          ),
          if (!tracking) _buildIdle(context, location) else _LiveStats(state: state),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(AppDimensions.spaceMd),
            child: tracking ? _buildControls(state) : _buildStart(),
          ),
        ]),
      ),
    );
  }

  Widget _buildIdle(BuildContext context, UserLocation? location) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.spaceMd, AppDimensions.spaceMd, AppDimensions.spaceMd, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SegmentedButton<ActivityType>(
          segments: [
            for (final t in ActivityType.values)
              ButtonSegment(value: t, label: Text(t.label), icon: Icon(activityIcon(t))),
          ],
          selected: {_selected},
          onSelectionChanged: (s) => setState(() => _selected = s.first),
        ),
        const SizedBox(height: AppDimensions.spaceXs),
        Text(
          location == null || location.isApproximate ? 'Locating you…' : 'GPS ready',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ]),
    );
  }

  Widget _buildStart() => SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton.icon(
          onPressed: _busy ? null : _start,
          icon: const Icon(Icons.play_arrow),
          label: Text(_busy ? 'Starting…' : 'Start ${_selected.label.toLowerCase()}'),
        ),
      );

  Widget _buildControls(TrackingState state) {
    final controller = ref.read(trackingControllerProvider.notifier);
    final paused = state.status == SessionStatus.paused;
    return Row(children: [
      Expanded(
        child: SizedBox(
          height: 52,
          child: FilledButton.tonalIcon(
            onPressed: paused ? controller.resume : controller.pause,
            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            label: Text(paused ? 'Resume' : 'Pause'),
          ),
        ),
      ),
      const SizedBox(width: AppDimensions.spaceSm),
      Expanded(
        child: SizedBox(
          height: 52,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: _confirmFinish,
            icon: const Icon(Icons.stop),
            label: const Text('Finish'),
          ),
        ),
      ),
    ]);
  }
}

class _LiveStats extends StatelessWidget {
  final TrackingState state;
  const _LiveStats({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = state.stats;
    final paused = state.status == SessionStatus.paused;
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.spaceMd),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(
            s.distanceKm.toStringAsFixed(2),
            style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 10),
            child: Text('km', style: theme.textTheme.titleMedium),
          ),
        ]),
        if (paused)
          Text('PAUSED', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.error)),
        const SizedBox(height: AppDimensions.spaceSm),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const _Stopwatch(),
          StatTile(label: 'Pace', value: ActivityStats.formatPace(s.currentPaceMinKm), unit: '/km'),
          StatTile(label: 'Avg pace', value: ActivityStats.formatPace(s.averagePaceMinKm), unit: '/km'),
        ]),
        const SizedBox(height: AppDimensions.spaceSm),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          StatTile(label: 'Speed', value: s.currentSpeedKmh.toStringAsFixed(1), unit: 'km/h'),
          StatTile(label: 'Steps', value: state.stepsAvailable ? '${s.steps ?? 0}' : 'N/A'),
          StatTile(label: 'Elev. gain', value: s.elevationGainM.round().toString(), unit: 'm'),
        ]),
      ]),
    );
  }
}

/// Tells the rider about problems they can fix (and how).
class _IssueBanner extends ConsumerWidget {
  final TrackingState state;
  const _IssueBanner({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.read(locationSourceProvider);
    final (String text, VoidCallback? action, String? actionLabel) = switch (state.issue) {
      TrackingIssue.none => ('', null, null),
      TrackingIssue.permissionDenied => (
          'Location permission is needed to record activities.',
          null,
          null,
        ),
      TrackingIssue.permissionDeniedForever => (
          'Location permission is blocked. Enable it in app settings.',
          source.openAppSettings,
          'Open settings',
        ),
      TrackingIssue.gpsDisabled => (
          'GPS is off. Turn on location to keep recording.',
          source.openLocationSettings,
          'Turn on',
        ),
      TrackingIssue.signalLost => ('Weak GPS signal. Your route may have a gap.', null, null),
      TrackingIssue.unavailable => (
          'Location is not available on this device. Run Pulse on an Android or iOS phone to record a route.',
          null,
          null,
        ),
    };
    if (state.issue == TrackingIssue.none) return const SizedBox.shrink();
    return MaterialBanner(
      content: Text(text),
      leading: const Icon(Icons.gps_off),
      actions: [
        if (action != null) TextButton(onPressed: action, child: Text(actionLabel!)) else const SizedBox.shrink(),
      ],
    );
  }
}

/// The on-screen stopwatch. It runs its own 250 ms timer and reads the
/// controller's clock directly, so it moves smoothly every second whether or
/// not a GPS fix arrives, and holds still while paused.
class _Stopwatch extends ConsumerStatefulWidget {
  const _Stopwatch();

  @override
  ConsumerState<_Stopwatch> createState() => _StopwatchState();
}

class _StopwatchState extends ConsumerState<_Stopwatch> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = ref.read(trackingControllerProvider.notifier).elapsed();
    return StatTile(label: 'Time', value: ActivityStats.formatDuration(elapsed));
  }
}
