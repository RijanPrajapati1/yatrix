import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../domain/activity_record.dart';
import '../../domain/activity_session.dart';
import '../../domain/activity_stats.dart';
import '../providers/pulse_providers.dart';
import '../providers/tracking_controller.dart';
import '../widgets/activity_summary_view.dart';

/// Home of the activity-tracking module: history, sync status and the entry
/// point for recording. Reached from Settings.
class PulseHubScreen extends ConsumerWidget {
  const PulseHubScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      final repo = await ref.read(activityRepositoryProvider.future);
      await repo.pullRemote();
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    await ref.read(syncControllerProvider.notifier).sync();
    ref.invalidate(activityHistoryProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(activityHistoryProvider);
    final tracking = ref.watch(trackingControllerProvider);
    // Starting the sync controller here makes it listen for connectivity
    // changes and upload anything saved while offline.
    final sync = ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: AppAppBar(
        title: 'Pulse',
        actions: [
          IconButton(
            tooltip: 'Sync now',
            icon: sync.running
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            onPressed: sync.running ? null : () => _refresh(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteNames.pulseTrack),
        icon: Icon(tracking.isTracking ? Icons.timer : Icons.fiber_manual_record),
        label: Text(tracking.isTracking ? 'Back to activity' : 'Record'),
      ),
      body: Column(children: [
        if (tracking.status == SessionStatus.idle) const _RecoveryBanner(),
        if (sync.last?.offline == true)
          const ListTile(
            dense: true,
            leading: Icon(Icons.cloud_off),
            title: Text('Offline. Saved activities will upload when you reconnect.'),
          ),
        Expanded(
          child: history.when(
            loading: () => const LoadingWidget(),
            // If the saved activities can't be read (for example in a browser,
            // where there is no on-device storage), show the same friendly
            // empty state instead of an error: there is simply nothing to list.
            error: (e, _) => const _EmptyHistory(),
            data: (items) => RefreshIndicator(
              onRefresh: () => _refresh(context, ref),
              child: items.isEmpty
                  ? const _EmptyHistory()
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => _ActivityTile(record: items[i]),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    // Scrollable so pull-to-refresh still works on an empty list.
    return ListView(children: const [
      SizedBox(height: 80),
      EmptyState(
        icon: Icons.directions_run,
        title: 'No activities yet',
        message: 'Record a walk, run or ride. It works without internet and uploads later.',
      ),
    ]);
  }
}

class _ActivityTile extends StatelessWidget {
  final ActivityRecord record;
  const _ActivityTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String label) = switch (record.syncStatus) {
      SyncStatus.synced => (Icons.cloud_done_outlined, 'Synced'),
      SyncStatus.pending => (Icons.cloud_upload_outlined, 'Waiting to upload'),
      SyncStatus.failed => (Icons.error_outline, record.lastError ?? 'Upload failed, will retry'),
      SyncStatus.draft => (Icons.edit_note, 'Unsaved'),
    };
    return ListTile(
      leading: CircleAvatar(child: Icon(activityIcon(record.type))),
      title: Text('${record.distanceKm.toStringAsFixed(2)} km · ${ActivityStats.formatDuration(Duration(seconds: record.durationSec))}'),
      subtitle: Text('${record.type.label} · ${DateFormat('d MMM, h:mm a').format(record.startTime.toLocal())}'),
      trailing: Tooltip(message: label, child: Icon(icon, color: record.syncStatus == SyncStatus.failed ? Theme.of(context).colorScheme.error : null)),
      onTap: () => context.push(RouteNames.pulseActivityPath(record.id)),
    );
  }
}

/// Offers to keep or drop a recording that was cut short (app killed, phone
/// restarted) or a finished one that was never saved.
class _RecoveryBanner extends ConsumerWidget {
  const _RecoveryBanner();

  Future<void> _recover(WidgetRef ref, ActivityRecord record, {required bool keep}) async {
    final repo = await ref.read(activityRepositoryProvider.future);
    if (keep) {
      await repo.finalizeRecovered(record.id);
      await repo.save(record.id);
    } else {
      await repo.discardDraft(record.id);
    }
    ref.invalidate(unfinishedActivityProvider);
    ref.invalidate(activityHistoryProvider);
    if (keep) ref.read(syncControllerProvider.notifier).sync();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(unfinishedActivityProvider).valueOrNull;
    if (record == null) return const SizedBox.shrink();
    return MaterialBanner(
      padding: const EdgeInsets.all(AppDimensions.spaceMd),
      leading: const Icon(Icons.restore),
      content: Text(
        'An unfinished ${record.type.label.toLowerCase()} from '
        '${DateFormat('d MMM, h:mm a').format(record.startTime.toLocal())} was recovered '
        '(${record.distanceKm.toStringAsFixed(2)} km).',
      ),
      actions: [
        TextButton(onPressed: () => _recover(ref, record, keep: false), child: const Text('Discard')),
        TextButton(onPressed: () => _recover(ref, record, keep: true), child: const Text('Save it')),
      ],
    );
  }
}
