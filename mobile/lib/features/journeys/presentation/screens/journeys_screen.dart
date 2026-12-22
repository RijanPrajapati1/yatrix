import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/status_pill.dart';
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

  static String _subtitle(List<Journey>? journeys) {
    if (journeys == null || journeys.isEmpty) return 'Your trips, mapped day by day';
    final open = journeys.where((j) => j.isOpen).length;
    final past = journeys.length - open;
    return [
      if (open > 0) '$open in progress',
      if (past > 0) open > 0 ? '$past past' : '$past ${past == 1 ? 'journey' : 'journeys'}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journeys = ref.watch(journeyListProvider);
    final tracker = ref.watch(journeyTrackerProvider);
    // Watching the shared sync controller makes it upload journeys too.
    ref.watch(syncControllerProvider);

    // Storage that cannot be read (e.g. in a browser) shows the same friendly
    // empty state instead of an error.
    final value = journeys.hasError ? const AsyncData(<Journey>[]) : journeys;
    // The journey in progress leads, as the featured card; past ones follow.
    final ordered = value.whenData((list) => [...list.where((j) => j.isOpen), ...list.where((j) => !j.isOpen)]);
    final list = ordered.valueOrNull;
    final hasOpen = list?.any((j) => j.isOpen) ?? false;
    final firstPastId = list?.where((j) => !j.isOpen).firstOrNull?.id;

    return BrandScaffold(
      title: 'Journeys',
      subtitle: _subtitle(list),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref, journeys.valueOrNull ?? const []),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New journey'),
      ),
      body: AsyncListView<Journey>(
        value: ordered,
        skeletonItem: (i) => Journey.skeleton(id: 'skeleton-$i'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
        itemBuilder: (context, journey) {
          if (journey.isOpen) {
            return _OpenJourneyCard(journey: journey, recording: tracker.tracking && tracker.journeyId == journey.id);
          }
          final card = _PastJourneyCard(journey: journey);
          if (!hasOpen || journey.id != firstPastId) return card;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Past journeys', padding: EdgeInsets.only(top: 14)),
              const SizedBox(height: 4),
              card,
            ],
          );
        },
        empty: const EmptyState(
          icon: Icons.explore_outlined,
          title: 'No journeys yet',
          message: 'Start a journey to map your route and keep photos and places from every stop. It works offline.',
        ),
        onRetry: () => ref.invalidate(journeyListProvider),
        onRefresh: () async {
          await ref.read(syncControllerProvider.notifier).sync();
          ref.invalidate(journeyListProvider);
        },
      ),
    );
  }
}

/// The journey in progress: a large card with its cover and a live
/// "Recording" badge while the route is being recorded.
class _OpenJourneyCard extends StatelessWidget {
  final Journey journey;
  final bool recording;
  const _OpenJourneyCard({required this.journey, required this.recording});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final day = journey.dayCount();
    return Material(
      color: tokens.surface,
      elevation: 3,
      shadowColor: AppColors.shadow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.accent.withValues(alpha: 0.4), width: 1.5),
      ),
      child: InkWell(
        onTap: () => context.push(RouteNames.journeyPath(journey.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppNetworkImage(url: journey.coverUrl, fallbackIcon: Icons.route_rounded),
                  if (recording)
                    const Positioned(
                      left: 12,
                      top: 12,
                      child: GlassPill(label: 'Recording', dotColor: AppColors.error, textColor: AppColors.errorDark),
                    ),
                  Positioned(right: 12, top: 12, child: _SyncGlassPill(journey: journey)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _Title(journey.title, size: 17)),
                      const SizedBox(width: 10),
                      const StatusPill(label: 'In progress', tone: PillTone.teal),
                    ],
                  ),
                  const SizedBox(height: 3),
                  _MetaLine([_dates(journey)]),
                  const SizedBox(height: 2),
                  _MetaLine([
                    'Day $day',
                    '${journey.distanceKm.toStringAsFixed(1)} km',
                    _stops(journey.stopCount),
                    journey.visibility.label,
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A finished journey: thumbnail, dates, totals, upload state and privacy.
class _PastJourneyCard extends StatelessWidget {
  final Journey journey;
  const _PastJourneyCard({required this.journey});

  @override
  Widget build(BuildContext context) {
    final days = journey.dayCount();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RouteNames.journeyPath(journey.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          child: Row(
            children: [
              AppNetworkImage(
                url: journey.coverUrl,
                width: 76,
                height: 76,
                fallbackIcon: Icons.route_rounded,
                borderRadius: BorderRadius.circular(16),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Title(journey.title, size: 15),
                    const SizedBox(height: 2),
                    _MetaLine([_dates(journey), '$days ${days == 1 ? 'day' : 'days'}']),
                    _MetaLine(['${journey.distanceKm.toStringAsFixed(1)} km', _stops(journey.stopCount)]),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _SyncPill(journey: journey),
                        StatusPill(label: journey.visibility.label, icon: visibilityIcon(journey.visibility), height: 24),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _stops(int n) => '$n ${n == 1 ? 'stop' : 'stops'}';

/// "Started 2 Apr 2026", "1–5 Mar 2026", "28 Feb – 3 Mar 2026".
String _dates(Journey journey) {
  final full = DateFormat('d MMM yyyy');
  final start = journey.startDate.toLocal();
  if (journey.isOpen) return 'Started ${full.format(start)}';
  final end = journey.endDate!.toLocal();
  if (start.year != end.year) return '${full.format(start)} – ${full.format(end)}';
  if (start.month != end.month) return '${DateFormat('d MMM').format(start)} – ${full.format(end)}';
  if (start.day != end.day) return '${start.day}–${full.format(end)}';
  return full.format(start);
}

IconData visibilityIcon(JourneyVisibility v) => switch (v) {
      JourneyVisibility.private => Icons.lock_outline_rounded,
      JourneyVisibility.followers => Icons.group_outlined,
      JourneyVisibility.public => Icons.public_rounded,
    };

/// Label, pill tone, dot color and the text shade used on white glass.
(String, PillTone, Color, Color) _syncLook(Journey journey) => switch (journey.syncStatus) {
      SyncStatus.synced => ('Synced', PillTone.success, AppColors.success, AppColors.successDark),
      SyncStatus.failed => ('Upload failed, will retry', PillTone.error, AppColors.error, AppColors.errorDark),
      _ => ('Waiting to upload', PillTone.warning, AppColors.warning, AppColors.warningDark),
    };

class _SyncPill extends StatelessWidget {
  final Journey journey;
  const _SyncPill({required this.journey});

  @override
  Widget build(BuildContext context) {
    final (label, tone, _, _) = _syncLook(journey);
    return Tooltip(
      message: journey.lastError ?? label,
      child: StatusPill(label: label, tone: tone, height: 24),
    );
  }
}

class _SyncGlassPill extends StatelessWidget {
  final Journey journey;
  const _SyncGlassPill({required this.journey});

  @override
  Widget build(BuildContext context) {
    final (label, _, dot, text) = _syncLook(journey);
    return Tooltip(
      message: journey.lastError ?? label,
      // White glass in both themes, so the text keeps its dark shade.
      child: GlassPill(label: label, dotColor: dot, textColor: text),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  final double size;
  const _Title(this.text, {required this.size});

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.titleMd.copyWith(
          color: context.appColors.textPrimary,
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      );
}

/// Muted facts joined by dots; each fact is its own text so a long line wraps
/// between facts, never inside one.
class _MetaLine extends StatelessWidget {
  final List<String> parts;
  const _MetaLine(this.parts);

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.bodySm.copyWith(color: context.appColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) Text('  ·  ', style: style),
          Text(parts[i], style: style),
        ],
      ],
    );
  }
}
