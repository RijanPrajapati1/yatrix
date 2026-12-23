import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/location/location_service.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/activity_session.dart';
import '../../domain/activity_stats.dart';
import '../../domain/activity_type.dart';
import '../providers/pulse_providers.dart';
import '../providers/tracking_controller.dart';
import '../widgets/activity_summary_view.dart';
import '../widgets/route_map.dart';

/// How far the map runs on under the rounded top of the control panel.
const _panelOverlap = 32.0;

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
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _danger(context)),
            child: const Text('Discard'),
          ),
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

    if (state.status == SessionStatus.finished) return _buildSummary(state);

    final tracking = state.isTracking;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    return PopScope(
      // Leaving mid-activity is fine (it keeps recording), but say so.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && tracking) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Still recording in the background')),
          );
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: context.appColors.background,
          body: Column(children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The map runs on under the panel's rounded corners.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    bottom: -_panelOverlap,
                    child: RouteMap(
                      route: state.route,
                      current: state.lastFix,
                      follow: true,
                      fallbackCenter: fallback,
                      controlsPadding: const EdgeInsets.fromLTRB(12, 12, 16, 16 + _panelOverlap),
                    ),
                  ),
                  // Keeps the status bar and the glass buttons readable on a
                  // bright map.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: top + 72,
                    child: const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x59000000), Color(0x00000000)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: top + 8,
                    child: Row(children: [
                      if (canPop)
                        GlassIconButton(
                          icon: tracking ? Icons.keyboard_arrow_down_rounded : Icons.arrow_back_rounded,
                          tooltip: tracking ? 'Minimize' : 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      const Spacer(),
                      _GpsPill(state: state, location: location),
                    ]),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: top + 64,
                    child: _IssueCard(state: state),
                  ),
                ],
              ),
            ),
            _Panel(child: tracking ? _buildRecording(state) : _buildIdle()),
          ]),
        ),
      ),
    );
  }

  Widget _buildSummary(TrackingState state) {
    final danger = _danger(context);
    return BrandScaffold(
      title: 'Activity summary',
      subtitle: 'Review it, then save',
      leading: BrandLeading.none,
      body: Column(children: [
        Expanded(
          child: ActivitySummaryView(
            type: state.type,
            startTime: state.startedAt ?? DateTime.now(),
            stats: state.stats,
            route: state.route,
            sectionTitle: 'Your stats',
            status: const StatusPill(label: 'Not saved', tone: PillTone.warning),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 20, offset: Offset(0, -6))],
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AppButton(label: 'Save activity', icon: Icons.check_rounded, onPressed: _save),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  onPressed: _discard,
                  style: TextButton.styleFrom(foregroundColor: danger),
                  child: const Text('Discard'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _buildIdle() {
    final tokens = context.appColors;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _TypeSegments(selected: _selected, onChanged: (t) => setState(() => _selected = t)),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.cloud_off_rounded, size: 16, color: tokens.textMuted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Works without internet. It uploads later.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13),
          ),
        ),
      ]),
      const SizedBox(height: 16),
      AppButton(
        label: _busy ? 'Starting…' : 'Start ${_selected.label.toLowerCase()}',
        icon: Icons.play_arrow_rounded,
        onPressed: _busy ? null : _start,
      ),
    ]);
  }

  Widget _buildRecording(TrackingState state) {
    final controller = ref.read(trackingControllerProvider.notifier);
    final paused = state.status == SessionStatus.paused;
    final s = state.stats;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        ActivityTypeTile(type: state.type, size: 26),
        const SizedBox(width: 8),
        StatusPill(
          label: paused ? 'PAUSED' : 'RECORDING',
          tone: paused ? PillTone.warning : PillTone.error,
          dotColor: paused ? null : AppColors.error,
        ),
      ]),
      const SizedBox(height: 4),
      const _Stopwatch(),
      const SizedBox(height: 14),
      _StatGrid(children: [
        _LiveStat(value: s.distanceKm.toStringAsFixed(2), label: 'km'),
        _LiveStat(value: ActivityStats.formatPace(s.currentPaceMinKm), label: 'Pace /km'),
        _LiveStat(value: s.currentSpeedKmh.toStringAsFixed(1), label: 'Speed km/h'),
        _LiveStat(value: '${s.elevationGainM.round()} m', label: 'Elev. gain'),
        _LiveStat(value: state.stepsAvailable ? '${s.steps ?? 0}' : 'N/A', label: 'Steps'),
        _LiveStat(value: ActivityStats.formatPace(s.averagePaceMinKm), label: 'Avg pace'),
      ]),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _RoundControl(
          icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          label: paused ? 'Resume' : 'Pause',
          style: paused ? _RoundStyle.primary : _RoundStyle.neutral,
          onPressed: paused ? controller.resume : controller.pause,
        ),
        const SizedBox(width: 32),
        _RoundControl(
          icon: Icons.stop_rounded,
          label: 'Finish',
          style: _RoundStyle.danger,
          onPressed: _confirmFinish,
        ),
      ]),
    ]);
  }
}

/// Red that reads as text on the current theme's surface.
Color _danger(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? AppColors.error : AppColors.errorDark;

/// The white sheet docked under the map that holds the controls.
class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: const [BoxShadow(color: Color(0x1F16232B), blurRadius: 24, offset: Offset(0, -6), spreadRadius: -4)],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: tokens.border, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 14),
            child,
          ]),
        ),
      ),
    );
  }
}

/// Walking / Running / Cycling as a segmented control.
class _TypeSegments extends StatelessWidget {
  final ActivityType selected;
  final ValueChanged<ActivityType> onChanged;

  const _TypeSegments({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (final t in ActivityType.values)
          Expanded(
            child: Semantics(
              selected: t == selected,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    color: t == selected ? (isDark ? tokens.background : tokens.surface) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: t == selected
                        ? const [BoxShadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 2))]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                      activityIcon(t),
                      size: 18,
                      color: t == selected
                          ? (isDark ? AppColors.primaryBright : AppColors.primaryDark)
                          : tokens.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        t.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelLg.copyWith(
                          fontSize: 13.5,
                          fontWeight: t == selected ? FontWeight.w800 : FontWeight.w600,
                          color: t == selected ? tokens.textPrimary : tokens.textSecondary,
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// GPS status as a frosted pill on the map.
class _GpsPill extends StatelessWidget {
  final TrackingState state;
  final UserLocation? location;

  const _GpsPill({required this.state, required this.location});

  @override
  Widget build(BuildContext context) {
    final located = state.isTracking ? state.lastFix != null : location != null && !location!.isApproximate;
    final (String label, Color dot) = switch (state.issue) {
      TrackingIssue.signalLost => ('Weak GPS signal', AppColors.warning),
      TrackingIssue.none when located => ('GPS ready', AppColors.success),
      TrackingIssue.none => ('Locating you…', AppColors.warning),
      _ => ('No GPS', AppColors.error),
    };
    return Semantics(
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            color: Colors.white.withValues(alpha: 0.92),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: dot.withValues(alpha: 0.25), spreadRadius: 4)],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: AppTextStyles.labelSm.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  final List<Widget> children;
  const _StatGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < children.length; i += 3) ...[
        if (i > 0) const SizedBox(height: 8),
        Row(children: [
          for (var j = i; j < i + 3 && j < children.length; j++) ...[
            if (j > i) const SizedBox(width: 8),
            Expanded(child: children[j]),
          ],
        ]),
      ],
    ]);
  }
}

/// One live number in the panel's grid.
class _LiveStat extends StatelessWidget {
  final String value;
  final String label;

  const _LiveStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: AppTextStyles.headlineMd.copyWith(
              color: tokens.textPrimary,
              fontSize: 20,
              letterSpacing: -0.4,
              height: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontSize: 11.5),
        ),
      ]),
    );
  }
}

enum _RoundStyle { neutral, primary, danger }

/// 76 px round control with its label underneath.
class _RoundControl extends StatelessWidget {
  final IconData icon;
  final String label;
  final _RoundStyle style;
  final VoidCallback onPressed;

  const _RoundControl({required this.icon, required this.label, required this.style, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final (Gradient? gradient, Color fill, Color iconColor, Color? glow) = switch (style) {
      _RoundStyle.neutral => (null, tokens.surfaceAlt, tokens.textPrimary, null),
      _RoundStyle.primary => (
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primaryBright, AppColors.primaryDark],
          ),
          AppColors.primary,
          Colors.white,
          AppColors.accent,
        ),
      _RoundStyle.danger => (
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF06A6E), AppColors.errorDark],
          ),
          AppColors.errorDark,
          Colors.white,
          AppColors.errorDark,
        ),
    };
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              gradient: gradient,
              boxShadow: glow == null
                  ? null
                  : [BoxShadow(color: glow.withValues(alpha: 0.55), blurRadius: 26, offset: const Offset(0, 14), spreadRadius: -12)],
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: onPressed, child: Icon(icon, size: 34, color: iconColor)),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppTextStyles.labelLg.copyWith(color: tokens.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ]),
      ),
    );
  }
}

/// Tells the rider about problems they can fix (and how), floating on the map.
class _IssueCard extends ConsumerWidget {
  final TrackingState state;
  const _IssueCard({required this.state});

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
    final tokens = context.appColors;
    final (fg, bg) = StatusPill.colorsFor(context, PillTone.warning);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x3316232B), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -6)],
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.gps_off_rounded, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodyMd.copyWith(color: tokens.textPrimary, fontSize: 13.5, height: 1.4),
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: action,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
              child: Text(actionLabel!),
            ),
          ],
        ]),
      ),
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
    final tokens = context.appColors;
    final elapsed = ref.read(trackingControllerProvider.notifier).elapsed();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          ActivityStats.formatDuration(elapsed),
          maxLines: 1,
          style: AppTextStyles.displayLg.copyWith(
            color: tokens.textPrimary,
            fontSize: 56,
            letterSpacing: -2,
            height: 1.05,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      Text('Time', style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontSize: 12.5)),
    ]);
  }
}
