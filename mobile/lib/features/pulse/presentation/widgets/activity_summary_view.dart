import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/activity_record.dart';
import '../../domain/activity_stats.dart';
import '../../domain/activity_type.dart';
import '../../domain/track_point.dart';
import 'route_map.dart';

IconData activityIcon(ActivityType type) => switch (type) {
      ActivityType.walking => Icons.directions_walk_rounded,
      ActivityType.running => Icons.directions_run_rounded,
      ActivityType.cycling => Icons.directions_bike_rounded,
    };

/// "walk", "run", "ride".
String activityNoun(ActivityType type) => switch (type) {
      ActivityType.walking => 'walk',
      ActivityType.running => 'run',
      ActivityType.cycling => 'ride',
    };

/// A name for an activity from when it started: "Morning ride",
/// "Evening walk".
String activityTitle(ActivityType type, DateTime start) {
  final hour = start.toLocal().hour;
  final part = switch (hour) {
    >= 5 && < 12 => 'Morning',
    >= 12 && < 17 => 'Afternoon',
    >= 17 && < 21 => 'Evening',
    _ => 'Night',
  };
  return '$part ${activityNoun(type)}';
}

/// Icon color and tile tint of each activity type: rides teal, runs orange,
/// walks violet. Readable on both themes.
(Color fg, Color bg) activityColors(BuildContext context, ActivityType type) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final (Color base, Color tint) = switch (type) {
    ActivityType.cycling => (AppColors.primaryDark, AppColors.primaryLight),
    ActivityType.running => (AppColors.secondaryDark, AppColors.secondaryLight),
    ActivityType.walking => (AppColors.violet, AppColors.violetLight),
  };
  if (!isDark) return (base, tint);
  return (Color.lerp(base, Colors.white, 0.5)!, base.withValues(alpha: 0.26));
}

/// Rounded-square tile with the activity type's icon.
class ActivityTypeTile extends StatelessWidget {
  final ActivityType type;
  final double size;

  const ActivityTypeTile({super.key, required this.type, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = activityColors(context, type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.31)),
      child: Icon(activityIcon(type), color: fg, size: size * 0.48),
    );
  }
}

/// Where a saved activity stands on its way to the server, as a small pill.
/// The full message (including the last upload error) is in the tooltip.
class ActivitySyncPill extends StatelessWidget {
  final SyncStatus status;
  final String? lastError;
  final double height;

  const ActivitySyncPill({super.key, required this.status, this.lastError, this.height = 26});

  @override
  Widget build(BuildContext context) {
    final (String short, String full, PillTone tone, IconData icon) = switch (status) {
      SyncStatus.synced => ('Synced', 'Synced', PillTone.success, Icons.cloud_done_rounded),
      SyncStatus.pending => ('Waiting', 'Waiting to upload', PillTone.warning, Icons.cloud_upload_rounded),
      SyncStatus.failed => ('Retrying', lastError ?? 'Upload failed, will retry', PillTone.error, Icons.error_outline_rounded),
      SyncStatus.draft => ('Unsaved', 'Unsaved', PillTone.neutral, Icons.edit_note_rounded),
    };
    return Tooltip(
      message: full,
      child: Semantics(
        label: full,
        excludeSemantics: true,
        child: StatusPill(label: short, tone: tone, icon: icon, height: height),
      ),
    );
  }
}

/// One labelled number on a card.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;

  const StatTile({super.key, required this.label, required this.value, this.unit});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _cardDecoration(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                text: value,
                style: AppTextStyles.headlineMd.copyWith(
                  color: tokens.textPrimary,
                  fontSize: 22,
                  letterSpacing: -0.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: AppTextStyles.labelLg.copyWith(color: tokens.textMuted, fontSize: 13, letterSpacing: 0),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context, {required double radius}) {
  final tokens = context.appColors;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: tokens.surface,
    borderRadius: BorderRadius.circular(radius),
    // A hairline keeps the edge visible in dark mode, where shadows vanish.
    border: Border.all(color: isDark ? tokens.border : tokens.border.withValues(alpha: 0.6)),
    boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)],
  );
}

/// A finished activity: what it was, the route on a map and every statistic.
/// Used for the post-finish summary and for opening a saved activity.
///
/// Its first card is meant to tuck into a [BrandScaffold]'s curve.
class ActivitySummaryView extends StatelessWidget {
  final ActivityType type;
  final DateTime startTime;
  final ActivityStats stats;
  final List<TrackPoint> route;

  /// At the end of the header card, e.g. the sync status.
  final Widget? status;

  /// Heading above the statistics.
  final String sectionTitle;

  /// Below the statistics, e.g. a delete button.
  final Widget? footer;

  const ActivitySummaryView({
    super.key,
    required this.type,
    required this.startTime,
    required this.stats,
    required this.route,
    this.status,
    this.sectionTitle = 'Activity summary',
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final date = DateFormat('EEE d MMM, h:mm a').format(startTime.toLocal());
    final count = NumberFormat.decimalPattern();
    final tiles = <Widget>[
      StatTile(label: 'Distance', value: stats.distanceKm.toStringAsFixed(2), unit: 'km'),
      StatTile(label: 'Time', value: ActivityStats.formatDuration(stats.duration)),
      StatTile(label: 'Avg pace', value: ActivityStats.formatPace(stats.averagePaceMinKm), unit: '/km'),
      StatTile(label: 'Avg speed', value: stats.averageSpeedKmh.toStringAsFixed(1), unit: 'km/h'),
      StatTile(label: 'Max speed', value: stats.maxSpeedKmh.toStringAsFixed(1), unit: 'km/h'),
      StatTile(label: 'Elevation gain', value: stats.elevationGainM.round().toString(), unit: 'm'),
      // Measured by the phone's step sensor, or absent: never estimated.
      StatTile(label: 'Steps', value: stats.steps == null ? 'Not available' : count.format(stats.steps)),
      // Always an estimate (MET x weight x time), so it is labelled as one.
      StatTile(label: 'Calories (est.)', value: count.format(stats.caloriesEstimated.round()), unit: 'kcal'),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: _cardDecoration(context, radius: 24),
          child: Row(
            children: [
              ActivityTypeTile(type: type, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activityTitle(type, startTime),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleLg.copyWith(
                        color: tokens.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$date · ${type.label}',
                      maxLines: 2,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (status != null) ...[const SizedBox(width: 8), status!],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 210,
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 20, offset: Offset(0, 8), spreadRadius: -6)],
          ),
          clipBehavior: Clip.antiAlias,
          child: route.isEmpty ? const _NoRoute() : RouteMap(route: route),
        ),
        const SizedBox(height: 22),
        Text(
          sectionTitle,
          style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: 10),
              Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ],
        if (stats.distanceKm == 0)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: tokens.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'No movement was recorded for this activity.',
                    style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        if (footer != null) ...[const SizedBox(height: 20), footer!],
      ],
    );
  }
}

class _NoRoute extends StatelessWidget {
  const _NoRoute();

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.route_rounded, size: 30, color: tokens.textMuted),
          const SizedBox(height: 8),
          Text(
            'No route was recorded',
            style: AppTextStyles.labelLg.copyWith(color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }
}
