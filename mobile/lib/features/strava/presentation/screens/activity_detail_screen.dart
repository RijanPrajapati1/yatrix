import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../domain/activity_record.dart';
import '../../domain/track_point.dart';
import '../providers/strava_providers.dart';
import '../widgets/activity_summary_view.dart';

final _routeProvider = FutureProvider.autoDispose.family<List<TrackPoint>, ActivityRecord>((ref, record) async {
  final repo = await ref.watch(activityRepositoryProvider.future);
  return repo.route(record);
});

/// A saved activity: route on the map plus all its statistics.
class ActivityDetailScreen extends ConsumerWidget {
  final String activityId;
  const ActivityDetailScreen({super.key, required this.activityId});

  Future<void> _delete(BuildContext context, WidgetRef ref, ActivityRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete activity?'),
        content: Text(record.syncStatus == SyncStatus.synced
            ? 'This removes it from your account and this phone.'
            : 'This removes it from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final repo = await ref.read(activityRepositoryProvider.future);
      await repo.delete(record);
      ref.invalidate(activityHistoryProvider);
      if (context.mounted) context.pop();
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(activityDetailProvider(activityId));
    return detail.when(
      loading: () => const Scaffold(appBar: AppAppBar(title: 'Activity'), body: LoadingWidget()),
      error: (e, _) => Scaffold(
        appBar: const AppAppBar(title: 'Activity'),
        body: AppErrorWidget(message: 'Could not load this activity', onRetry: () => ref.invalidate(activityDetailProvider(activityId))),
      ),
      data: (record) {
        if (record == null) {
          return const Scaffold(appBar: AppAppBar(title: 'Activity'), body: Center(child: Text('Activity not found')));
        }
        final route = ref.watch(_routeProvider(record));
        return Scaffold(
          appBar: AppAppBar(
            title: record.type.label,
            actions: [
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref, record),
              ),
            ],
          ),
          body: ActivitySummaryView(
            type: record.type,
            startTime: record.startTime,
            stats: record.stats,
            // The map shows once the route loads; stats are available at once.
            route: route.valueOrNull ?? const [],
          ),
        );
      },
    );
  }
}
