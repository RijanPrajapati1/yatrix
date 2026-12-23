import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/ride_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/ride.dart';
import '../../domain/entities/ride_participant.dart';
import '../providers/ride_providers.dart';
import '../widgets/ride_flow_widgets.dart';

class RideParticipantsScreen extends ConsumerWidget {
  final String rideId;

  const RideParticipantsScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participantsAsync = ref.watch(rideParticipantsProvider(rideId));
    // Usually already loaded by the details screen; gives the header and the
    // summary their ride title, capacity and date.
    final ride = ref.watch(rideDetailsProvider(rideId)).valueOrNull;

    return BrandScaffold(
      title: 'Participants',
      subtitle: ride == null ? null : '${ride.title} · ${ride.participantCount} of ${ride.maxParticipants}',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _SummaryCard(ride: ride, participants: participantsAsync.valueOrNull),
          ),
          Expanded(
            child: AsyncListView<_Group>(
              // Organizer, then approved riders, then pending requests.
              value: participantsAsync.whenData(
                (all) => [
                  for (final status in _order)
                    if (all.where((p) => p.status == status).toList() case final people when people.isNotEmpty)
                      _Group(status, people),
                ],
              ),
              skeletonItem: (i) => _Group(
                RideJoinStatus.approved,
                [for (var j = 0; j < 3; j++) RideParticipant.skeleton(id: 'skeleton-$i-$j')],
              ),
              skeletonCount: 2,
              padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, group) => _GroupSection(
                group: group,
                onTap: (participant) => context.push(RouteNames.userProfilePath(participant.userId)),
              ),
              empty: const EmptyState(
                icon: Icons.groups_outlined,
                title: 'No participants yet',
                message: 'Riders who join will show up here.',
              ),
              onRetry: () => ref.invalidate(rideParticipantsProvider(rideId)),
              onRefresh: () async {
                ref.invalidate(rideParticipantsProvider(rideId));
                await ref.read(rideParticipantsProvider(rideId).future);
              },
            ),
          ),
        ],
      ),
    );
  }

  static const _order = [RideJoinStatus.organizer, RideJoinStatus.approved, RideJoinStatus.pending];
}

class _Group {
  final RideJoinStatus status;
  final List<RideParticipant> people;

  const _Group(this.status, this.people);

  String get title => switch (status) {
        RideJoinStatus.organizer => 'Organizer',
        RideJoinStatus.pending => 'Pending',
        RideJoinStatus.declined => 'Declined',
        _ => 'Approved',
      };
}

/// The tucked card: how full the ride is, at a glance.
class _SummaryCard extends StatelessWidget {
  final Ride? ride;
  final List<RideParticipant>? participants;

  const _SummaryCard({required this.ride, required this.participants});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final ride = this.ride;
    final going = ride?.participantCount ??
        participants?.where((p) => p.status == RideJoinStatus.organizer || p.status == RideJoinStatus.approved).length;
    final pending = participants?.where((p) => p.status == RideJoinStatus.pending).length;
    final headline = going == null
        ? "Who's going"
        : ride == null
            ? '$going going'
            : '$going of ${ride.maxParticipants} going';
    final meta = [
      if (pending != null) pending == 1 ? '1 pending request' : '$pending pending requests',
      if (ride != null) '${ride.date.toWeekdayMonthDay}, ${ride.date.toTime}',
    ].join(' · ');
    final fill = ride == null || ride.maxParticipants == 0
        ? null
        : (ride.participantCount / ride.maxParticipants).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  style: AppTextStyles.titleLg.copyWith(color: tokens.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (ride != null) RideSpotsPill(ride: ride),
            ],
          ),
          const SizedBox(height: 12),
          _FillBar(value: fill),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(meta, style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }
}

/// 8 px capacity bar in the brand gradient; an empty track until the ride
/// has loaded.
class _FillBar extends StatelessWidget {
  final double? value;

  const _FillBar({required this.value});

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Semantics(
      value: value == null ? null : '${(value * 100).round()}% full',
      child: Container(
        height: 8,
        decoration: BoxDecoration(color: context.appColors.primaryLight, borderRadius: BorderRadius.circular(999)),
        alignment: Alignment.centerLeft,
        child: value == null || value == 0
            ? null
            : FractionallySizedBox(
                widthFactor: value,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(colors: [AppColors.primaryBright, AppColors.accent]),
                  ),
                ),
              ),
      ),
    );
  }
}

class _GroupSection extends StatelessWidget {
  final _Group group;
  final ValueChanged<RideParticipant> onTap;

  const _GroupSection({required this.group, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 10),
          child: RideGroupCaption(label: group.title, count: group.people.length),
        ),
        DecoratedBox(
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
            child: Column(
              children: [
                for (var i = 0; i < group.people.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 70, color: tokens.divider),
                  _ParticipantRow(participant: group.people[i], onTap: () => onTap(group.people[i])),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  final RideParticipant participant;
  final VoidCallback onTap;

  const _ParticipantRow({required this.participant, required this.onTap});

  String get _subtitle => switch (participant.status) {
        RideJoinStatus.organizer => 'Created ${participant.joinedAt.timeAgo}',
        RideJoinStatus.pending => 'Requested ${participant.joinedAt.timeAgo}',
        _ => 'Joined ${participant.joinedAt.timeAgo}',
      };

  Widget get _pill => switch (participant.status) {
        RideJoinStatus.organizer => const OrganizerPill(),
        RideJoinStatus.pending => const StatusPill(label: 'Pending', tone: PillTone.warning),
        RideJoinStatus.declined => const StatusPill(label: 'Declined', tone: PillTone.error),
        _ => const StatusPill(label: 'Approved', tone: PillTone.success),
      };

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            AppAvatar(imageUrl: participant.avatarUrl, name: participant.name, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    participant.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _pill,
          ],
        ),
      ),
    );
  }
}
