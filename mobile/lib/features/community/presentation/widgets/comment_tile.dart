import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../domain/entities/comment.dart';

/// A comment as a speech bubble, with its time, like and delete under it.
class CommentTile extends StatelessWidget {
  final Comment comment;
  final VoidCallback? onLike;

  /// Shown when set (the comment's author or the post's author may delete).
  final VoidCallback? onDelete;

  const CommentTile({super.key, required this.comment, this.onLike, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final red = isDark ? AppColors.error : AppColors.errorDark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppAvatar(imageUrl: comment.userAvatarUrl, name: comment.userName, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
                decoration: BoxDecoration(
                  color: tokens.surface,
                  border: Border.all(color: tokens.border),
                  // The sharp corner points at the avatar.
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLg.copyWith(
                        color: tokens.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      comment.text,
                      style: AppTextStyles.bodyLg.copyWith(color: tokens.textPrimary, fontSize: 14.5, height: 1.45),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Row(
                  children: [
                    Text(
                      comment.time.timeAgo,
                      style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    _CommentAction(
                      label: '${comment.isLiked ? 'Liked' : 'Like'} · ${comment.likeCount}',
                      semanticLabel: comment.isLiked
                          ? 'Unlike comment, ${comment.likeCount} likes'
                          : 'Like comment, ${comment.likeCount} likes',
                      icon: comment.isLiked ? Icons.favorite_rounded : null,
                      color: comment.isLiked ? red : tokens.textMuted,
                      onTap: onLike,
                    ),
                    if (onDelete != null)
                      _CommentAction(label: 'Delete', semanticLabel: 'Delete comment', color: red, onTap: onDelete),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small text action under a comment, still 40 px tall to hit.
class _CommentAction extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;

  const _CommentAction({required this.label, required this.semanticLabel, this.icon, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 13, color: AppColors.error), const SizedBox(width: 4)],
                Text(label, style: AppTextStyles.labelSm.copyWith(color: color, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
