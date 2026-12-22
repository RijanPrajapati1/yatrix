import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../domain/entities/conversation.dart';

/// One chat in the inbox: avatar, name, time, last message and unread count.
class ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final VoidCallback onTap;

  /// The signed-in user sent the last message: shown as "You: …".
  final bool lastFromMe;

  const ConversationTile({super.key, required this.conversation, required this.onTap, this.lastFromMe = false});

  /// Time for the inbox: the clock today, then "Yesterday", the weekday
  /// within a week, and the date after that.
  static String timeLabel(DateTime time) {
    if (time.isToday) return time.toTime;
    if (time.relativeDayLabel == 'Yesterday') return 'Yesterday';
    final age = DateTime.now().difference(time);
    if (!age.isNegative && age.inDays < 7) return DateFormat('EEE').format(time);
    return time.toMonthDay;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unread = conversation.unreadCount > 0;
    final teal = isDark ? AppColors.primaryBright : AppColors.primary;
    final preview = conversation.lastMessage.isEmpty
        ? 'No messages yet'
        : (lastFromMe ? 'You: ${conversation.lastMessage}' : conversation.lastMessage);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            AppAvatar(imageUrl: conversation.userAvatarUrl, name: conversation.userName, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          conversation.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleMd.copyWith(
                            color: tokens.textPrimary,
                            fontSize: 15.5,
                            fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeLabel(conversation.lastMessageTime),
                        style: AppTextStyles.labelSm.copyWith(
                          color: unread ? teal : tokens.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyMd.copyWith(
                            color: unread ? tokens.textPrimary : tokens.textSecondary,
                            fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (unread) ...[
                        const SizedBox(width: 8),
                        _UnreadCount(count: conversation.unreadCount),
                      ],
                    ],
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

class _UnreadCount extends StatelessWidget {
  final int count;

  const _UnreadCount({required this.count});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count unread',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 22),
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(999)),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: AppTextStyles.caption.copyWith(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
