import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../core/utils/duration_format.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/ride_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../messages/presentation/providers/message_providers.dart';
import '../../../ride_requests/presentation/providers/ride_request_providers.dart';
import '../../domain/entities/ride.dart';
import '../providers/ride_providers.dart';
import '../widgets/participant_avatars_row.dart';
import '../widgets/ride_flow_widgets.dart';
import '../widgets/ride_join_action_bar.dart';

class RideDetailsScreen extends ConsumerStatefulWidget {
  final String rideId;

  const RideDetailsScreen({super.key, required this.rideId});

  @override
  ConsumerState<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends ConsumerState<RideDetailsScreen> {
  bool _actionLoading = false;

  void _showError(Object error) {
    if (!mounted) return;
    final message = error is AppException ? error.message : 'Something went wrong. Please try again.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs a join/leave action with the loading state and error SnackBar.
  Future<bool> _runAction(Future<void> Function() action) async {
    setState(() => _actionLoading = true);
    try {
      await action();
      return true;
    } catch (error) {
      _showError(error);
      return false;
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<void> _requestToJoin() async {
    final ok = await _runAction(() => ref.read(rideActionsControllerProvider).requestToJoin(widget.rideId));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request sent to the organizer!')));
    }
  }

  Future<void> _cancelRequest() async {
    await _runAction(() => ref.read(rideActionsControllerProvider).cancelRequest(widget.rideId));
  }

  Future<void> _cancelRide(Ride ride) async {
    final confirmed = await showCancelRideDialog(context);
    if (!confirmed || !mounted) return;
    final ok = await _runAction(() => ref.read(rideActionsControllerProvider).cancelRide(ride.id));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('"${ride.title}" was cancelled.')));
      context.pop();
    }
  }

  Future<void> _messageOrganizer(Ride ride) async {
    try {
      final conversation = await ref
          .read(messageActionsControllerProvider)
          .openConversationWith(
            userId: ride.organizerId,
            userName: ride.organizerName,
            userAvatarUrl: ride.organizerAvatarUrl,
          );
      if (mounted) context.push(RouteNames.conversationPath(conversation.id));
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(rideDetailsProvider(widget.rideId));
    try {
      await ref.read(rideDetailsProvider(widget.rideId).future);
    } catch (_) {
      // The error state shows the failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final rideAsync = ref.watch(rideDetailsProvider(widget.rideId));
    final ride = rideAsync.valueOrNull;
    // The organizer's button shows how many requests wait for an answer.
    final pendingRequests = ride != null && ride.isOrganizer
        ? ref
                  .watch(rideRequestsForRideProvider(widget.rideId))
                  .valueOrNull
                  ?.where((r) => r.status == RideRequestStatus.pending)
                  .length ??
              0
        : 0;

    return Scaffold(
      backgroundColor: context.appColors.background,
      body: rideAsync.when(
        loading: () => const _StateFrame(child: LoadingWidget()),
        error: (e, st) => _StateFrame(
          child: AppErrorWidget(
            message: e.toString(),
            onRetry: () => ref.invalidate(rideDetailsProvider(widget.rideId)),
          ),
        ),
        // Light status bar icons over the photo and the teal bar.
        data: (ride) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: _RideDetailsContent(
            ride: ride,
            onRefresh: _refresh,
            onCancelRide: ride.isOrganizer && !ride.hasStarted ? () => _cancelRide(ride) : null,
            onEditRide: ride.isOrganizer && !ride.hasStarted
                ? () => context.push(RouteNames.editRidePath(ride.id))
                : null,
          ),
        ),
      ),
      bottomNavigationBar: rideAsync.maybeWhen(
        data: (ride) => RideJoinActionBar(
          ride: ride,
          isLoading: _actionLoading,
          pendingRequests: pendingRequests,
          onRequestToJoin: _requestToJoin,
          onCancelRequest: _cancelRequest,
          onManageRequests: () => context.push(RouteNames.rideRequestsPath(ride.id)),
          onMessageOrganizer: () => _messageOrganizer(ride),
        ),
        orElse: () => null,
      ),
    );
  }
}

/// Loading and error states keep a way back, since there is no header yet.
class _StateFrame extends StatelessWidget {
  final Widget child;

  const _StateFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 8,
          left: 12,
          child: Material(
            color: context.appColors.surface,
            shape: const CircleBorder(),
            elevation: 2,
            shadowColor: AppColors.shadow,
            child: IconButton(
              icon: Icon(Icons.arrow_back_rounded, color: context.appColors.textPrimary),
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ],
    );
  }
}

class _RideDetailsContent extends StatefulWidget {
  final Ride ride;
  final Future<void> Function() onRefresh;
  final VoidCallback? onCancelRide;
  final VoidCallback? onEditRide;

  const _RideDetailsContent({required this.ride, required this.onRefresh, this.onCancelRide, this.onEditRide});

  @override
  State<_RideDetailsContent> createState() => _RideDetailsContentState();
}

class _RideDetailsContentState extends State<_RideDetailsContent> {
  final _scroll = ScrollController();

  /// Photo height below the status bar, from the design's 330 px board.
  static const _photoHeight = 286.0;

  /// How far the content sheet rides up over the photo.
  static const _sheetOverlap = 26.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Ride get ride => widget.ride;

  Future<void> _openDirections(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': ride.meetingPoint});
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open maps on this device')));
    }
  }

  Future<void> _openMenu(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(buttonContext).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset(0, box.size.height + 8), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(const Offset(0, 8)), ancestor: overlay);
    final danger = dangerColor(buttonContext);
    final value = await showMenu<String>(
      context: buttonContext,
      position: RelativeRect.fromRect(Rect.fromPoints(topLeft, bottomRight), Offset.zero & overlay.size),
      constraints: const BoxConstraints(minWidth: 200),
      items: [
        if (widget.onEditRide != null)
          const PopupMenuItem(
            value: 'edit',
            child: _MenuRow(icon: Icons.edit_outlined, label: 'Edit ride'),
          ),
        if (widget.onCancelRide != null)
          PopupMenuItem(
            value: 'cancel',
            child: _MenuRow(icon: Icons.cancel_outlined, label: 'Cancel ride', color: danger),
          ),
      ],
    );
    if (value == 'edit') widget.onEditRide?.call();
    if (value == 'cancel') widget.onCancelRide?.call();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final headerHeight = top + _photoHeight;
    final hasMenu = widget.onCancelRide != null || widget.onEditRide != null;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          edgeOffset: top + 56,
          child: SingleChildScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            child: Stack(
              children: [
                SizedBox(
                  height: headerHeight,
                  width: double.infinity,
                  child: _PhotoHeader(ride: ride),
                ),
                Padding(
                  padding: EdgeInsets.only(top: headerHeight - _sheetOverlap),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.appColors.background,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                    child: _Body(ride: ride, onDirections: () => _openDirections(context)),
                  ),
                ),
              ],
            ),
          ),
        ),
        // The clear bar floats over the photo; once the photo scrolls away
        // it fills with the brand teal and picks up the ride's title.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) {
              final offset = _scroll.hasClients ? _scroll.offset : 0.0;
              final fadeStart = headerHeight - top - 56 - 60;
              final t = ((offset - fadeStart) / 48).clamp(0.0, 1.0);
              return _TopBar(
                fill: t,
                title: ride.title,
                actions: [
                  if (hasMenu)
                    Builder(
                      builder: (buttonContext) => GlassIconButton(
                        icon: Icons.more_horiz_rounded,
                        tooltip: 'Ride options',
                        onPressed: () => _openMenu(buttonContext),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  /// 0 over the photo (clear), 1 once the photo has scrolled away (teal).
  final double fill;
  final String title;
  final List<Widget> actions;

  const _TopBar({required this.fill, required this.title, required this.actions});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark ? AppColors.brandGradientDark : AppColors.brandGradient;
    return Container(
      height: top + 60,
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 8),
      decoration: BoxDecoration(
        gradient: fill == 0
            ? null
            : LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [for (final c in colors.take(2)) c.withValues(alpha: fill)],
              ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: fill < 1
            ? null
            : const [BoxShadow(color: AppColors.shadowBrand, blurRadius: 20, offset: Offset(0, 8), spreadRadius: -12)],
      ),
      child: Row(
        children: [
          GlassIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ExcludeSemantics(
              excluding: fill < 0.5,
              child: IgnorePointer(
                child: Opacity(
                  opacity: fill,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleLg.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final action in actions) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MenuRow({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.appColors.textPrimary;
    return Row(
      children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(width: 12),
        Text(
          label,
          style: AppTextStyles.labelLg.copyWith(color: fg, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// The cover photo with the ride's difficulty, type, title and start time
/// laid over its darkened bottom.
class _PhotoHeader extends StatelessWidget {
  final Ride ride;

  const _PhotoHeader({required this.ride});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(url: ride.imageUrl, fallbackIcon: ride.rideType.icon),
        // Keeps the status bar and the glass buttons readable on a bright sky.
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 140,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x59000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.3, 1],
              colors: [Color(0x00000000), AppColors.scrim],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 44,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  RideDifficultyBadge(difficulty: ride.difficulty),
                  GlassPill(label: ride.rideType.label, icon: ride.rideType.icon, dark: true),
                ],
              ),
              const SizedBox(height: 10),
              Semantics(
                header: true,
                child: Text(
                  ride.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.displayLg.copyWith(color: Colors.white, height: 1.12),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: Colors.white.withValues(alpha: 0.92)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${ride.date.toWeekdayMonthDay} · Starts at ${ride.date.toTime}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLg.copyWith(
                        color: Colors.white.withValues(alpha: 0.94),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  final Ride ride;
  final VoidCallback onDirections;

  const _Body({required this.ride, required this.onDirections});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    void openParticipants() => context.push(RouteNames.rideParticipantsPath(ride.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ride.joinStatus == RideJoinStatus.declined) ...[
          _DeclinedNotice(reason: ride.myRequest?.declineReason),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: _StatTile(value: '${ride.distanceKm.toStringAsFixed(0)} km', label: 'Distance'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(value: formatDuration(ride.durationMinutes), label: 'Duration'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                value: ride.difficulty.label,
                label: 'Difficulty',
                color: readableTone(context, ride.difficulty.color),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _OrganizerCard(ride: ride),
        const SizedBox(height: 22),
        RideSectionTitle(
          "Who's going",
          trailing: RideTextLink(label: 'See everyone', onPressed: openParticipants),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            ParticipantAvatarsRow(
              avatarUrls: ride.participantAvatars,
              totalCount: ride.participantCount,
              onTap: openParticipants,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${ride.participantCount} of ${ride.maxParticipants} going',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelLg.copyWith(color: tokens.textSecondary, fontSize: 13),
              ),
            ),
            RideSpotsPill(ride: ride),
          ],
        ),
        const SizedBox(height: 24),
        RideSectionTitle('About this ${ride.rideType.category.activitySingular.toLowerCase()}'),
        const SizedBox(height: 8),
        Text(
          ride.description,
          style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.6),
        ),
        const SizedBox(height: 24),
        const RideSectionTitle('Meeting point'),
        const SizedBox(height: 10),
        _MeetingPointCard(ride: ride, onDirections: onDirections),
        if (ride.requirements.isNotEmpty) ...[
          const SizedBox(height: 24),
          const RideSectionTitle('What to bring'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final item in ride.requirements) _RequirementPill(label: item)],
          ),
        ],
      ],
    );
  }
}

/// White rounded card with the redesign's soft shadow.
BoxDecoration _cardDecoration(BuildContext context, {double radius = 20}) {
  final tokens = context.appColors;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: tokens.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: isDark ? tokens.border : tokens.border.withValues(alpha: 0.6)),
    boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)],
  );
}

class _StatTile extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;

  const _StatTile({required this.value, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: _cardDecoration(context, radius: 18),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleMd.copyWith(
              color: color ?? tokens.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _OrganizerCard extends StatelessWidget {
  final Ride ride;

  const _OrganizerCard({required this.ride});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final name = ride.isOrganizer ? '${ride.organizerName} (you)' : ride.organizerName;
    return DecoratedBox(
      decoration: _cardDecoration(context),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(RouteNames.userProfilePath(ride.organizerId)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                AppAvatar(imageUrl: ride.organizerAvatarUrl, name: ride.organizerName, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMd.copyWith(
                          color: tokens.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Organizer · View profile',
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MeetingPointCard extends StatelessWidget {
  final Ride ride;
  final VoidCallback onDirections;

  const _MeetingPointCard({required this.ride, required this.onDirections});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: _cardDecoration(context),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.location_on_rounded, color: AppColors.mapPin, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ride.meetingPoint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelLg.copyWith(
                    color: tokens.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Starts at ${ride.date.toTime}',
                  style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onDirections,
            style: TextButton.styleFrom(
              backgroundColor: tokens.primaryLight,
              foregroundColor: isDark ? Color.lerp(AppColors.primaryBright, Colors.white, 0.35) : AppColors.primaryDark,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            icon: const Icon(Icons.near_me_rounded, size: 16),
            label: const Text('Directions'),
          ),
        ],
      ),
    );
  }
}

class _RequirementPill extends StatelessWidget {
  final String label;

  const _RequirementPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, size: 16, color: isDark ? AppColors.primaryBright : AppColors.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.labelLg.copyWith(
                color: tokens.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeclinedNotice extends StatelessWidget {
  final String? reason;

  const _DeclinedNotice({this.reason});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasReason = reason != null && reason!.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.errorDark.withValues(alpha: 0.22) : AppColors.errorLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: dangerColor(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasReason
                  ? 'The organizer declined your request: "${reason!.trim()}". You can ask again.'
                  : 'The organizer declined your request. You can ask again.',
              style: AppTextStyles.bodyMd.copyWith(color: tokens.textPrimary, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
