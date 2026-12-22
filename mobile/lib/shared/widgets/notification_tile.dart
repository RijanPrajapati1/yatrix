import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/enums/notification_type.dart';
import '../../core/extensions/date_time_extensions.dart';
import '../../features/notifications/domain/entities/notification_item.dart';
import 'app_avatar.dart';

/// One notification: who did it (with a small badge for what), the
/// sentence, when, an unread dot and a delete button.
class NotificationTile extends StatelessWidget {
  final NotificationItem notification;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const NotificationTile({super.key, required this.notification, this.onTap, this.onDelete});

  /// The type's color, deepened where needed so the white icon on the badge
  /// stays legible (3:1).
  static Color badgeColor(NotificationType type) => switch (type) {
        NotificationType.requestApproved => AppColors.successDark,
        NotificationType.requestDeclined || NotificationType.like => AppColors.errorDark,
        NotificationType.newMessage || NotificationType.comment || NotificationType.other => AppColors.infoDark,
        NotificationType.rideUpdated || NotificationType.placeReview => AppColors.warningDark,
        NotificationType.rideReminder || NotificationType.announcement => AppColors.secondaryDark,
        NotificationType.newFollower || NotificationType.newRideRequest => AppColors.primary,
      };

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unread = !notification.isRead;
    final actor = notification.actorName?.trim() ?? '';
    // Server sentences start with the actor ("Sita Rai approved your
    // request…"): bold the name, the way the design reads.
    final leadsWithActor = actor.isNotEmpty && notification.description.startsWith(actor);
    final textStyle = AppTextStyles.bodyMd.copyWith(color: tokens.textPrimary, height: 1.45);
    final bold = textStyle.copyWith(fontWeight: FontWeight.w700);

    return Material(
      color: unread ? tokens.primaryLight.withValues(alpha: isDark ? 0.55 : 0.5) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 14, onDelete == null ? 14 : 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Leading(notification: notification),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      leadsWithActor
                          ? TextSpan(children: [
                              TextSpan(text: actor, style: bold),
                              TextSpan(text: notification.description.substring(actor.length)),
                            ])
                          : TextSpan(children: [
                              TextSpan(text: notification.title, style: bold),
                              if (notification.description.isNotEmpty) TextSpan(text: '\n${notification.description}'),
                            ]),
                      style: textStyle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      notification.time.timeAgo,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                    ),
                  ],
                ),
              ),
              if (unread)
                Semantics(
                  label: 'Unread',
                  child: Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(left: 8, top: 7),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.primaryBright : AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (onDelete != null)
                SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton(
                    tooltip: 'Delete notification',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline_rounded, size: 19, color: tokens.textMuted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The actor's avatar with a small type badge, or the type's icon for
/// notifications from the app itself.
class _Leading extends StatelessWidget {
  final NotificationItem notification;

  const _Leading({required this.notification});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final type = notification.type;
    final color = NotificationTile.badgeColor(type);
    final hasActor = notification.actorAvatarUrl != null || (notification.actorName?.trim().isNotEmpty ?? false);

    if (!hasActor) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isDark ? color.withValues(alpha: 0.28) : Color.alphaBlend(color.withValues(alpha: 0.12), tokens.surface),
          shape: BoxShape.circle,
        ),
        child: Icon(type.icon, color: isDark ? type.color : color, size: 21),
      );
    }

    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AppAvatar(imageUrl: notification.actorAvatarUrl, name: notification.actorName ?? notification.title, size: 44),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.surface, width: 2.5),
              ),
              child: Icon(type.icon, size: 11, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
