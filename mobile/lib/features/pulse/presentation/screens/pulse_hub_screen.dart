import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/status_pill.dart';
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
    final offline = sync.last?.offline == true;
    // If the saved activities can't be read (for example in a browser, where
    // there is no on-device storage), show the same friendly empty state
    // instead of an error: there is simply nothing to list.
    final items = history.hasError ? const <ActivityRecord>[] : history.valueOrNull;

    return BrandScaffold(
      title: 'Pulse',
      subtitle: 'Walks, runs and rides',
      actions: [_SyncButton(running: sync.running, onPressed: () => _refresh(context, ref))],
      body: RefreshIndicator(
        onRefresh: () => _refresh(context, ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: 40 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (offline) ...[const _OfflineNotice(), const SizedBox(height: 14)],
            _RecordCard(
              tracking: tracking.isTracking,
              activity: activityNoun(tracking.type),
              onTap: () => context.push(RouteNames.pulseTrack),
            ),
            if (tracking.status == SessionStatus.idle) const _RecoveryCard(),
            _HistoryHeader(items: items ?? const []),
            if (items == null)
              const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
            else if (items.isEmpty)
              const EmptyState(
                icon: Icons.directions_run_rounded,
                title: 'No activities yet',
                message: 'Your saved walks, runs and rides will show up here.',
              )
            else
              for (final record in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _ActivityCard(record: record),
                ),
          ],
        ),
      ),
    );
  }
}

/// "Sync now" on the brand curve, with a spinner while a pass runs.
class _SyncButton extends StatelessWidget {
  final bool running;
  final VoidCallback onPressed;

  const _SyncButton({required this.running, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: running ? null : onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white.withValues(alpha: 0.75),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        shape: const StadiumBorder(),
        textStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w700),
      ),
      icon: running
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.sync_rounded, size: 18),
      label: Text(running ? 'Syncing…' : 'Sync now'),
    );
  }
}

/// Amber notice tucked into the curve while the phone is offline.
class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice();

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = StatusPill.colorsFor(context, PillTone.warning);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        // Opaque so the teal curve does not show through the tint.
        color: Color.alphaBlend(bg, context.appColors.surface),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)],
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline. Saved activities will upload when you reconnect.',
              style: AppTextStyles.labelLg.copyWith(
                fontSize: 13,
                height: 1.35,
                color: isDark ? fg : const Color(0xFF6E3A07),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The way into recording: a big brand card with a record button.
class _RecordCard extends StatelessWidget {
  final bool tracking;
  final String activity;
  final VoidCallback onTap;

  const _RecordCard({required this.tracking, required this.activity, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final title = tracking ? 'Back to activity' : 'Record';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        child: Container(
          height: 190,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(color: AppColors.shadowBrand, blurRadius: 40, offset: Offset(0, 22), spreadRadius: -22),
            ],
          ),
          child: Material(
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF0E7C72), Color(0xFF0A4A50), Color(0xFF0B1E2E)]
                      : const [AppColors.primaryBright, AppColors.primaryDark, Color(0xFF0B2E3A)],
                  stops: const [0, 0.55, 1],
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: Stack(
                  children: [
                    const Positioned(left: 0, right: 0, bottom: 0, height: 70, child: BrandRidge(opacity: 0.12)),
                    const Positioned(right: -60, top: -80, child: BrandGlow(size: 240, opacity: 0.18)),
                    Positioned(
                      left: 22,
                      top: 22,
                      right: 120,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tracking ? 'RECORDING NOW' : 'READY WHEN YOU ARE',
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.displayLg.copyWith(
                              color: Colors.white,
                              fontSize: tracking ? 26 : 30,
                              letterSpacing: -0.9,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tracking
                                ? 'Your $activity keeps recording in the background.'
                                : 'Record a walk, run or ride. It works without internet and uploads later.',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(right: 22, bottom: 22, child: _RecordButton(tracking: tracking)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The orange record dot with its soft halo.
class _RecordButton extends StatelessWidget {
  final bool tracking;

  const _RecordButton({required this.tracking});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF8A5B), Color(0xFFF25A22)],
        ),
        boxShadow: [
          BoxShadow(color: AppColors.secondary.withValues(alpha: 0.22), spreadRadius: 10),
          BoxShadow(color: AppColors.secondary.withValues(alpha: 0.10), spreadRadius: 22),
        ],
      ),
      alignment: Alignment.center,
      child: tracking
          ? const Icon(Icons.timer_rounded, color: Colors.white, size: 32)
          : Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
    );
  }
}

/// "Your activities" with this week's distance.
class _HistoryHeader extends StatelessWidget {
  final List<ActivityRecord> items;

  const _HistoryHeader({required this.items});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final now = DateTime.now();
    final weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final weekKm = items
        .where((r) => !r.startTime.toLocal().isBefore(weekStart))
        .fold<double>(0, (sum, r) => sum + r.distanceKm);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              'Your activities',
              style: AppTextStyles.titleLg.copyWith(
                color: tokens.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (weekKm > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                'This week · ${weekKm.toStringAsFixed(1)} km',
                style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final ActivityRecord record;
  const _ActivityCard({required this.record});

  static String _day(DateTime start) {
    final local = start.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat('EEE').format(local);
    return DateFormat('d MMM').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final duration = ActivityStats.formatDuration(Duration(seconds: record.durationSec));
    return Card(
      child: InkWell(
        onTap: () => context.push(RouteNames.pulseActivityPath(record.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            children: [
              ActivityTypeTile(type: record.type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activityTitle(record.type, record.startTime),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(
                        color: tokens.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_day(record.startTime)} · ${record.distanceKm.toStringAsFixed(2)} km · $duration',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ActivitySyncPill(status: record.syncStatus, lastError: record.lastError, height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Offers to keep or drop a recording that was cut short (app killed, phone
/// restarted) or a finished one that was never saved.
class _RecoveryCard extends ConsumerWidget {
  const _RecoveryCard();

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
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final when = DateFormat('d MMM, h:mm a').format(record.startTime.toLocal());
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: tokens.secondaryLight,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.restore_rounded,
                      size: 22,
                      color: isDark ? AppColors.secondary : AppColors.secondaryDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unfinished ${activityNoun(record.type)} · '
                          '${ActivityStats.formatDuration(Duration(seconds: record.durationSec))}',
                          style: AppTextStyles.titleMd.copyWith(
                            color: tokens.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${record.distanceKm.toStringAsFixed(2)} km from $when was recovered.',
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StatusPill(label: 'Unsaved', tone: PillTone.warning, height: 24),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton(
                    onPressed: () => _recover(ref, record, keep: false),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.error : AppColors.errorDark,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Discard'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _recover(ref, record, keep: true),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                      child: const Text('Save it'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
