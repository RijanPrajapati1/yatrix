import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../pulse/presentation/providers/pulse_providers.dart';
import '../../domain/journey.dart';
import '../providers/journey_providers.dart';
import '../providers/journey_tracker.dart';
import '../widgets/journey_form_sheet.dart';

/// Home of Journeys: multi-day trips with a route, photos and places.
class JourneysScreen extends ConsumerWidget {
  const JourneysScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref, List<Journey> journeys) async {
    final open = journeys.where((j) => j.isOpen).firstOrNull;
    if (open != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End your current journey before starting a new one')));
      context.push(RouteNames.journeyPath(open.id));
      return;
    }
    final form = await showJourneyForm(context);
    if (form == null) return;
    final repo = await ref.read(journeyRepositoryProvider.future);
    final journey = await repo.create(title: form.title, description: form.description, visibility: form.visibility);
    ref.invalidate(journeyListProvider);
    ref.read(syncControllerProvider.notifier).sync();
    if (context.mounted) context.push(RouteNames.journeyPath(journey.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journeys = ref.watch(journeyListProvider);
    final tracker = ref.watch(journeyTrackerProvider);
    // Watching the shared sync controller makes it upload journeys too.
    ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: const AppAppBar(title: 'Journeys'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref, journeys.valueOrNull ?? const []),
        icon: const Icon(Icons.add),
        label: const Text('New journey'),
      ),
      body: AsyncListView<Journey>(
        // Storage that cannot be read (e.g. in a browser) shows the same friendly
        // empty state instead of an error.
        value: journeys.hasError ? const AsyncData(<Journey>[]) : journeys,
        skeletonItem: (i) => Journey.skeleton(id: 'skeleton-$i'),
        padding: const EdgeInsets.fromLTRB(AppDimensions.spaceMd, AppDimensions.spaceMd, AppDimensions.spaceMd, 96),
        itemBuilder: (context, journey) => _JourneyCard(
          journey: journey,
          recording: tracker.tracking && tracker.journeyId == journey.id,
        ),
        empty: const _EmptyJourneys(),
        onRetry: () => ref.invalidate(journeyListProvider),
        onRefresh: () async {
          await ref.read(syncControllerProvider.notifier).sync();
          ref.invalidate(journeyListProvider);
        },
      )
    );
  }
}

class _EmptyJourneys extends StatelessWidget {
  const _EmptyJourneys();

  @override
  Widget build(BuildContext context) {
    return ListView(children: const [
      SizedBox(height: 80),
      EmptyState(
        icon: Icons.explore_outlined,
        title: 'No journeys yet',
        message: 'Start a journey to map your route and keep photos and places from every stop. It works offline.',
      ),
    ]);
  }
}

class _JourneyCard extends StatelessWidget {
  final Journey journey;
  final bool recording;
  const _JourneyCard({required this.journey, required this.recording});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = DateFormat('d MMM yyyy');
    final range = journey.isOpen
        ? 'Started ${dates.format(journey.startDate.toLocal())}'
        : '${dates.format(journey.startDate.toLocal())} - ${dates.format(journey.endDate!.toLocal())}';
    final (IconData icon, String label) = switch (journey.syncStatus) {
      SyncStatus.synced => (Icons.cloud_done_outlined, 'Synced'),
      SyncStatus.failed => (Icons.error_outline, journey.lastError ?? 'Upload failed, will retry'),
      _ => (Icons.cloud_upload_outlined, 'Waiting to upload'),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RouteNames.journeyPath(journey.id)),
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spaceMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(journey.title, style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (journey.isOpen)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(recording ? Icons.fiber_manual_record : Icons.pause_circle_outline, size: 14),
                  label: Text(recording ? 'Recording' : 'In progress'),
                ),
              Tooltip(message: label, child: Icon(icon, size: 20, color: journey.syncStatus == SyncStatus.failed ? theme.colorScheme.error : null)),
            ]),
            const SizedBox(height: 2),
            Text(range, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppDimensions.spaceSm),
            Wrap(spacing: AppDimensions.spaceMd, children: [
              _Meta(Icons.calendar_today_outlined, '${journey.dayCount()} ${journey.dayCount() == 1 ? 'day' : 'days'}'),
              _Meta(Icons.route, '${journey.distanceKm.toStringAsFixed(1)} km'),
              _Meta(Icons.place_outlined, '${journey.stopCount} ${journey.stopCount == 1 ? 'stop' : 'stops'}'),
              _Meta(Icons.lock_outline, journey.visibility.label),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: Theme.of(context).hintColor),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ]);
}
