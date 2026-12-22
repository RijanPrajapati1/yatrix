import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/enums/ride_enums.dart';
import '../../core/extensions/date_time_extensions.dart';
import '../../core/utils/duration_format.dart';
import '../../features/rides/domain/entities/ride.dart';
import 'app_avatar.dart';
import 'app_network_image.dart';
import 'status_pill.dart';

/// A ride in a list. [large] is the featured hero on Home (title over the
/// photo), [compact] fits a horizontal carousel, and the default is the
/// full-width list card.
class RideCard extends StatelessWidget {
  final Ride ride;
  final VoidCallback? onTap;
  final bool large;
  final bool compact;

  const RideCard({super.key, required this.ride, this.onTap, this.large = false, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? AppDimensions.radiusLg : 24),
        side: BorderSide(color: context.appColors.border.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        onTap: onTap,
        child: large ? _buildLarge(context) : _buildStandard(context),
      ),
    );
  }

  String get _when => '${ride.date.relativeDayLabel} · ${ride.date.toTime}';
  String get _going => '${ride.participantCount} of ${ride.maxParticipants} going';

  /// The featured hero on Home: date and title over the photo, organizer
  /// and spots underneath.
  Widget _buildLarge(BuildContext context) {
    final tokens = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 190,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppNetworkImage(url: ride.imageUrl, fallbackIcon: ride.rideType.icon),
              const _BottomScrim(),
              Positioned(top: 14, left: 14, child: RideDifficultyBadge(difficulty: ride.difficulty)),
              if (_status(ride) case final status?) Positioned(top: 14, right: 14, child: _StatusBadge(status: status)),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _when,
                      style: AppTextStyles.labelSm.copyWith(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ride.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headlineMd.copyWith(color: Colors.white, height: 1.15, letterSpacing: -0.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Row(
            children: [
              AppAvatar(imageUrl: ride.organizerAvatarUrl, name: ride.organizerName, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ride.organizerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Icon(Icons.route_rounded, size: 13, color: tokens.textMuted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${ride.distanceKm.toStringAsFixed(0)} km · $_going',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimensions.spaceSm),
              RideSpotsPill(ride: ride),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStandard(BuildContext context) {
    final tokens = context.appColors;
    if (compact) {
      // A carousel card: just enough to decide whether to tap.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 120,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppNetworkImage(url: ride.imageUrl, fallbackIcon: ride.rideType.icon),
                Positioned(top: 10, left: 10, child: RideDifficultyBadge(difficulty: ride.difficulty)),
                if (_status(ride) case final status?)
                  Positioned(top: 10, right: 10, child: _StatusBadge(status: status)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ride.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(_when, style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _going,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.spaceXs),
                    RideSpotsPill(ride: ride, height: 22),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    // The full-width list card.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 150,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppNetworkImage(url: ride.imageUrl, fallbackIcon: ride.rideType.icon),
              const _BottomScrim(),
              Positioned(top: 12, left: 12, child: RideDifficultyBadge(difficulty: ride.difficulty)),
              if (_status(ride) case final status?) Positioned(top: 12, right: 12, child: _StatusBadge(status: status)),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSm.copyWith(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    _RideStats(ride: ride, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ride.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 4),
              _MetaLine(icon: Icons.place_outlined, label: ride.meetingPoint, color: tokens.textMuted),
              const SizedBox(height: 12),
              Row(
                children: [
                  AppAvatar(imageUrl: ride.organizerAvatarUrl, name: ride.organizerName, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ride.organizerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary, fontSize: 12.5),
                    ),
                  ),
                  Text(
                    '${ride.participantCount}/${ride.maxParticipants}',
                    style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 10),
                  RideSpotsPill(ride: ride, height: 24),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the current rider has to do with this ride, if anything.
_RideStatus? _status(Ride ride) => switch (ride.joinStatus) {
      RideJoinStatus.organizer => const _RideStatus('Organizing', Icons.star_rounded, AppColors.primary),
      RideJoinStatus.approved => const _RideStatus('Joined', Icons.check_circle_rounded, AppColors.successDark),
      RideJoinStatus.pending => const _RideStatus('Requested', Icons.hourglass_top_rounded, AppColors.warningDark),
      RideJoinStatus.declined => const _RideStatus('Declined', Icons.block_rounded, AppColors.errorDark),
      RideJoinStatus.none => ride.isInProgress
          ? const _RideStatus('In progress', Icons.directions_bike_rounded, Colors.black87)
          : null,
    };

class _RideStatus {
  final String label;
  final IconData icon;
  final Color color;

  const _RideStatus(this.label, this.icon, this.color);
}

class _StatusBadge extends StatelessWidget {
  final _RideStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(8, 0, 11, 0),
      decoration: BoxDecoration(
        color: status.color,
        borderRadius: BorderRadius.circular(AppDimensions.radiusPill),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(status.label, style: AppTextStyles.labelSm.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1)),
        ],
      ),
    );
  }
}

/// Frosted pill with a colored dot, readable on any photo.
class RideDifficultyBadge extends StatelessWidget {
  final RideDifficulty difficulty;

  const RideDifficultyBadge({super.key, required this.difficulty});

  @override
  Widget build(BuildContext context) {
    return GlassPill(label: difficulty.label, dotColor: difficulty.color, textColor: difficulty.color);
  }
}

/// "4 spots left", "2 spots left" (amber, filling up) or "Full".
class RideSpotsPill extends StatelessWidget {
  final Ride ride;
  final double height;

  const RideSpotsPill({super.key, required this.ride, this.height = 26});

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, ride.maxParticipants - ride.participantCount);
    return StatusPill.spots(ride.isFull ? 0 : left, height: height);
  }
}

/// "34 km · 3h 30m".
class _RideStats extends StatelessWidget {
  final Ride ride;
  final Color? color;

  const _RideStats({required this.ride, this.color});

  @override
  Widget build(BuildContext context) {
    final muted = color ?? context.appColors.textSecondary;
    final style = AppTextStyles.labelSm.copyWith(color: muted);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.route_rounded, size: 14, color: muted),
        const SizedBox(width: 3),
        Text('${ride.distanceKm.toStringAsFixed(0)} km', style: style),
        const SizedBox(width: 8),
        Icon(Icons.timer_outlined, size: 14, color: muted),
        const SizedBox(width: 3),
        Text(formatDuration(ride.durationMinutes), style: style),
      ],
    );
  }
}

class _MetaLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MetaLine({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color.withValues(alpha: 0.85)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySm.copyWith(color: color, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

/// Darkens the bottom of a photo so white text on it stays legible.
class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.35, 1],
          colors: [Colors.transparent, AppColors.scrim],
        ),
      ),
    );
  }
}
