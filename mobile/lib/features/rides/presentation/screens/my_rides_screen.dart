import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/ride.dart';
import '../providers/ride_providers.dart';
import '../widgets/ride_flow_widgets.dart';

class MyRidesScreen extends StatelessWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: BrandScaffold(
        title: 'My Rides',
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: _SegmentedTabs(labels: ['Upcoming', 'Past', 'Organized', 'Joined']),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _RideListTab(
                    provider: myUpcomingRidesProvider,
                    emptyMessage: 'You have no upcoming rides yet.',
                    action: _EmptyAction.find,
                  ),
                  _RideListTab(provider: pastRidesProvider, emptyMessage: 'Rides you complete will show up here.'),
                  _RideListTab(
                    provider: organizedRidesProvider,
                    emptyMessage: 'Rides you organize will show up here.',
                    action: _EmptyAction.create,
                  ),
                  _RideListTab(
                    provider: joinedRidesProvider,
                    emptyMessage: 'Rides you join will show up here.',
                    action: _EmptyAction.find,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tucked card: a segmented control driving the tab view, so the lists
/// still swipe.
class _SegmentedTabs extends StatelessWidget {
  final List<String> labels;

  const _SegmentedTabs({required this.labels});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.border.withValues(alpha: 0.7)),
        boxShadow: const [
          BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
        ],
      ),
      child: TabBar(
        tabs: [for (final label in labels) Tab(height: 44, child: Text(label, maxLines: 1))],
        indicator: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14)),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        splashBorderRadius: BorderRadius.circular(14),
        labelColor: Colors.white,
        unselectedLabelColor: tokens.textMuted,
        labelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800),
        unselectedLabelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The next step offered on an empty tab.
enum _EmptyAction { none, find, create }

class _RideListTab extends ConsumerWidget {
  final FutureProvider<List<Ride>> provider;
  final String emptyMessage;
  final _EmptyAction action;

  const _RideListTab({required this.provider, required this.emptyMessage, this.action = _EmptyAction.none});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncListView<Ride>(
      value: ref.watch(provider),
      skeletonItem: (i) => Ride.skeleton(id: 'skeleton-$i'),
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.paddingOf(context).bottom + 24),
      itemBuilder: (context, ride) => _MyRideTile(
        ride: ride,
        onTap: () => context.push(RouteNames.rideDetailsPath(ride.id)),
      ),
      empty: EmptyState(
        icon: Icons.route_rounded,
        title: 'Nothing here yet',
        message: emptyMessage,
        actionLabel: switch (action) {
          _EmptyAction.find => 'Find a ride',
          _EmptyAction.create => 'Create a ride',
          _EmptyAction.none => null,
        },
        onAction: switch (action) {
          _EmptyAction.find => () => context.go(RouteNames.rides),
          _EmptyAction.create => () => context.push(RouteNames.createRide),
          _EmptyAction.none => null,
        },
      ),
      onRetry: () => ref.invalidate(provider),
      onRefresh: () async {
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
    );
  }
}

/// A compact row for the rider's own rides: thumbnail, title, when, and
/// where they stand with it.
class _MyRideTile extends StatelessWidget {
  final Ride ride;
  final VoidCallback onTap;

  const _MyRideTile({required this.ride, required this.onTap});

  String get _meta {
    final when = ride.hasEnded ? ride.date.toWeekdayMonthDay : '${ride.date.relativeDayLabel} · ${ride.date.toTime}';
    return '$when · ${ride.distanceKm.toStringAsFixed(0)} km';
  }

  /// The organizer cares how full their ride is; shown beside the pill.
  String? get _going => ride.isOrganizer && !ride.hasEnded ? '${ride.participantCount} of ${ride.maxParticipants} going' : null;

  Widget? _pill() {
    const height = 24.0;
    if (ride.isInProgress) return const StatusPill(label: 'In progress', tone: PillTone.info, height: height);
    if (ride.hasEnded) {
      return StatusPill(label: ride.isOrganizer ? 'Organized' : 'Completed', tone: PillTone.teal, height: height);
    }
    return switch (ride.joinStatus) {
      RideJoinStatus.organizer => const OrganizerPill(label: 'Organizing', height: height),
      RideJoinStatus.approved => const StatusPill(label: 'Joined', tone: PillTone.success, height: height),
      RideJoinStatus.pending => const StatusPill(label: 'Requested', tone: PillTone.warning, height: height),
      RideJoinStatus.declined => const StatusPill(label: 'Declined', tone: PillTone.error, height: height),
      RideJoinStatus.none => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pill = _pill();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? tokens.border : tokens.border.withValues(alpha: 0.6)),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
            child: Row(
              children: [
                AppNetworkImage(
                  url: ride.imageUrl,
                  width: 76,
                  height: 76,
                  fallbackIcon: ride.rideType.icon,
                  borderRadius: BorderRadius.circular(16),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ride.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMd.copyWith(
                          color: tokens.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                      ),
                      if (pill != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            pill,
                            if (_going case final going?) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  going,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
