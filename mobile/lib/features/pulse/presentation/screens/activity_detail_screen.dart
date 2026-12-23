import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../domain/activity_record.dart';
import '../../domain/track_point.dart';
import '../providers/pulse_providers.dart';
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
      loading: () => const BrandScaffold(title: 'Activity', tuck: false, body: LoadingWidget()),
      error: (e, _) => BrandScaffold(
        title: 'Activity',
        tuck: false,
        body: AppErrorWidget(
          message: 'Could not load this activity',
          onRetry: () => ref.invalidate(activityDetailProvider(activityId)),
        ),
      ),
      data: (record) {
        if (record == null) {
          return const BrandScaffold(
            title: 'Activity',
            tuck: false,
            body: EmptyState(
              icon: Icons.directions_run_rounded,
              title: 'Activity not found',
              message: 'It may have been deleted on another device.',
            ),
          );
        }
        final route = ref.watch(_routeProvider(record));
        final danger = _danger(context);
        return BrandScaffold(
          title: 'Activity',
          body: ActivitySummaryView(
            type: record.type,
            startTime: record.startTime,
            stats: record.stats,
            // The map shows once the route loads; stats are available at once.
            route: route.valueOrNull ?? const [],
            status: ActivitySyncPill(status: record.syncStatus, lastError: record.lastError),
            footer: SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () => _delete(context, ref, record),
                style: OutlinedButton.styleFrom(
                  foregroundColor: danger,
                  side: BorderSide(color: danger.withValues(alpha: 0.6), width: 1.2),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                label: const Text('Delete activity'),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Red that reads as text on the current theme's surface.
Color _danger(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? AppColors.error : AppColors.errorDark;
