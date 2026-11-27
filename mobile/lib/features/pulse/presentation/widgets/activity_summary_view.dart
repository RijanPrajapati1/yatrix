import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../domain/activity_stats.dart';
import '../../domain/activity_type.dart';
import '../../domain/track_point.dart';
import 'route_map.dart';

IconData activityIcon(ActivityType type) => switch (type) {
      ActivityType.walking => Icons.directions_walk,
      ActivityType.running => Icons.directions_run,
      ActivityType.cycling => Icons.directions_bike,
    };

/// One labelled number.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;

  const StatTile({super.key, required this.label, required this.value, this.unit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            text: value,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            children: [
              if (unit != null)
                TextSpan(text: ' $unit', style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            ],
          ),
        ),
      ],
    );
  }
}

/// A finished activity: map of the route plus every statistic. Used for the
/// post-finish summary and for opening a saved activity.
class ActivitySummaryView extends StatelessWidget {
  final ActivityType type;
  final DateTime startTime;
  final ActivityStats stats;
  final List<TrackPoint> route;

  const ActivitySummaryView({
    super.key,
    required this.type,
    required this.startTime,
    required this.stats,
    required this.route,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateFormat('EEE d MMM, h:mm a').format(startTime.toLocal());
    final tiles = <Widget>[
      StatTile(label: 'Distance', value: stats.distanceKm.toStringAsFixed(2), unit: 'km'),
      StatTile(label: 'Time', value: ActivityStats.formatDuration(stats.duration)),
      StatTile(label: 'Avg pace', value: ActivityStats.formatPace(stats.averagePaceMinKm), unit: '/km'),
      StatTile(label: 'Avg speed', value: stats.averageSpeedKmh.toStringAsFixed(1), unit: 'km/h'),
      StatTile(label: 'Max speed', value: stats.maxSpeedKmh.toStringAsFixed(1), unit: 'km/h'),
      StatTile(label: 'Elevation gain', value: stats.elevationGainM.round().toString(), unit: 'm'),
      // Measured by the phone's step sensor, or absent: never estimated.
      StatTile(label: 'Steps', value: stats.steps?.toString() ?? 'Not available'),
      // Always an estimate (MET x weight x time), so it is labelled as one.
      StatTile(label: 'Calories (est.)', value: stats.caloriesEstimated.round().toString(), unit: 'kcal'),
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 260,
          child: route.isEmpty
              ? Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const Text('No route was recorded'),
                )
              : RouteMap(route: route),
        ),
        Padding(
          padding: const EdgeInsets.all(AppDimensions.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(activityIcon(type)),
                const SizedBox(width: AppDimensions.spaceXs),
                Text(type.label, style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(date, style: theme.textTheme.bodySmall),
              ]),
              const SizedBox(height: AppDimensions.spaceMd),
              Wrap(
                runSpacing: AppDimensions.spaceMd,
                children: [
                  for (final t in tiles) SizedBox(width: (MediaQuery.sizeOf(context).width - 32) / 2, child: t),
                ],
              ),
              if (stats.distanceKm == 0)
                Padding(
                  padding: const EdgeInsets.only(top: AppDimensions.spaceMd),
                  child: Text('No movement was recorded for this activity.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
