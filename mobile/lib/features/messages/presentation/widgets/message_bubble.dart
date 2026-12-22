import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../domain/entities/message.dart';

/// One message: teal gradient on the right for mine, a white card on the
/// left for theirs, with the time tucked into the corner.
class MessageBubble extends StatelessWidget {
  final Message message;

  const MessageBubble({super.key, required this.message});

  // Deep enough under white text to pass AA across the whole gradient.
  static const _mineGradient = [AppColors.primary, AppColors.primaryDark];

  @override
  Widget build(BuildContext context) {
    final isMe = message.isMe;
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const big = Radius.circular(20);
    const small = Radius.circular(6);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, constraints) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.76),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              gradient: isMe
                  ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _mineGradient)
                  : null,
              color: isMe ? null : tokens.surface,
              border: isMe || !isDark ? null : Border.all(color: tokens.border),
              borderRadius: BorderRadius.only(
                topLeft: big,
                topRight: big,
                bottomLeft: isMe ? big : small,
                bottomRight: isMe ? small : big,
              ),
              boxShadow: isDark
                  ? null
                  : [
                      if (isMe)
                        const BoxShadow(color: Color(0x660B7D72), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -12)
                      else ...const [
                        BoxShadow(color: Color(0x0F10232B), blurRadius: 2, offset: Offset(0, 1)),
                        BoxShadow(color: Color(0x1F10232B), blurRadius: 12, offset: Offset(0, 4), spreadRadius: -6),
                      ],
                    ],
            ),
            // As wide as the longer of the text and the time, so short
            // messages stay left-aligned with the time on the right.
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message.text,
                    style: AppTextStyles.bodyLg.copyWith(
                      color: isMe ? Colors.white : tokens.textPrimary,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message.sentAt.toChatTimestamp,
                    textAlign: TextAlign.right,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isMe ? Colors.white.withValues(alpha: 0.8) : tokens.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
