import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../domain/entities/ride.dart';

/// Bottom action bar on the ride details screen. Renders the correct action
/// (request / pending / joined / organizer) based on [ride.joinStatus].
///
/// Riders get a message button next to the main action; the organizer gets
/// one wide Manage Requests button with the number of open requests.
class RideJoinActionBar extends StatelessWidget {
  final Ride ride;
  final bool isLoading;
  final VoidCallback onRequestToJoin;
  final VoidCallback onCancelRequest;
  final VoidCallback onManageRequests;
  final VoidCallback onMessageOrganizer;

  /// Open join requests, shown on the organizer's button when above zero.
  final int pendingRequests;

  const RideJoinActionBar({
    super.key,
    required this.ride,
    required this.isLoading,
    required this.onRequestToJoin,
    required this.onCancelRequest,
    required this.onManageRequests,
    required this.onMessageOrganizer,
    this.pendingRequests = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(top: BorderSide(color: tokens.border.withValues(alpha: 0.7))),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              if (!ride.isOrganizer) ...[
                _MessageButton(onPressed: onMessageOrganizer),
                const SizedBox(width: 10),
              ],
              Expanded(child: _buildPrimaryAction(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryAction(BuildContext context) {
    switch (ride.joinStatus) {
      case RideJoinStatus.organizer:
        return _BarButton(
          label: 'Manage Requests',
          icon: Icons.groups_2_outlined,
          style: _BarStyle.primary,
          count: pendingRequests,
          onPressed: onManageRequests,
        );
      case RideJoinStatus.approved:
        return _BarButton(
          label: "You're Going · Leave Ride",
          icon: Icons.check_circle_rounded,
          style: _BarStyle.tint,
          isLoading: isLoading,
          onPressed: onCancelRequest,
        );
      case RideJoinStatus.pending:
        return _BarButton(
          label: 'Request Pending · Cancel',
          icon: Icons.hourglass_top_rounded,
          style: _BarStyle.ghost,
          isLoading: isLoading,
          onPressed: onCancelRequest,
        );
      case RideJoinStatus.declined:
      case RideJoinStatus.none:
        if (ride.hasStarted) {
          return _BarButton(
            label: ride.hasEnded ? 'Ride Ended' : 'Ride In Progress',
            icon: ride.hasEnded ? Icons.flag_rounded : Icons.directions_bike_rounded,
            style: _BarStyle.off,
            onPressed: null,
          );
        }
        if (ride.isFull) {
          return const _BarButton(label: 'Ride Full', icon: Icons.block_rounded, style: _BarStyle.off, onPressed: null);
        }
        return _BarButton(
          label: ride.joinStatus == RideJoinStatus.declined ? 'Ask Again' : 'Request to Join',
          icon: ride.rideType.category.icon,
          style: _BarStyle.accent,
          isLoading: isLoading,
          onPressed: onRequestToJoin,
        );
    }
  }
}

/// Square tinted chat button beside the main action.
class _MessageButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _MessageButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Message organizer',
      child: Semantics(
        button: true,
        label: 'Message organizer',
        excludeSemantics: true,
        child: Material(
          color: context.appColors.primaryLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: AppDimensions.buttonHeight,
              height: AppDimensions.buttonHeight,
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 22,
                color: isDark ? AppColors.primaryBright : AppColors.primaryDark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The looks of the main action, from the design's action-bar spec:
/// orange to join, teal gradient for the organizer, a teal tint once you're
/// going, an outline while a request waits, and a flat grey when nothing can
/// be done.
enum _BarStyle { accent, primary, tint, ghost, off }

class _BarButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final _BarStyle style;
  final VoidCallback? onPressed;
  final bool isLoading;
  final int count;

  const _BarButton({
    required this.label,
    required this.icon,
    required this.style,
    required this.onPressed,
    this.isLoading = false,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null && !isLoading;

    final (Color fg, Color? bg, Gradient? gradient, BorderSide? side) = switch (style) {
      _BarStyle.accent => (Colors.white, AppColors.secondaryDark, null, null),
      _BarStyle.primary => (
          Colors.white,
          null,
          const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: AppColors.buttonGradient),
          null,
        ),
      // In dark mode the logo teal is lifted a little so the label passes AA
      // on the deep teal tint.
      _BarStyle.tint => (
          isDark ? Color.lerp(AppColors.primaryBright, Colors.white, 0.35)! : AppColors.primaryDark,
          tokens.primaryLight,
          null,
          null,
        ),
      _BarStyle.ghost => (
          tokens.textPrimary,
          tokens.surface,
          null,
          BorderSide(color: isDark ? tokens.border : AppColors.inputBorder, width: 1.2),
        ),
      _BarStyle.off => (tokens.textMuted, tokens.surfaceAlt, null, null),
    };
    final iconColor = switch (style) {
      _BarStyle.ghost => isDark ? AppColors.warning : AppColors.warningDark,
      _ => fg,
    };
    final shadow = switch (style) {
      _BarStyle.accent when enabled => const [
          BoxShadow(color: Color(0x55C2410C), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8),
        ],
      _BarStyle.primary when enabled => const [
          BoxShadow(color: AppColors.shadowBrand, blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8),
        ],
      _ => null,
    };
    final radius = BorderRadius.circular(16);

    return Semantics(
      button: true,
      enabled: enabled,
      label: count > 0 ? '$label, $count new' : label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          gradient: gradient,
          borderRadius: radius,
          border: side == null ? null : Border.fromBorderSide(side),
          boxShadow: shadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            child: SizedBox(
              height: AppDimensions.buttonHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isLoading)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
                      )
                    else
                      Icon(icon, size: 19, color: iconColor),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.button.copyWith(color: fg),
                      ),
                    ),
                    if (count > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        constraints: const BoxConstraints(minWidth: 24),
                        height: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: AppTextStyles.labelSm.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1),
                        ),
                      ),
                    ],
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
