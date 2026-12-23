import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../domain/entities/community_post.dart';

/// A post in the community feed: author, text, photo and a like / comment /
/// share row. [detailed] is the roomier version at the top of the post
/// screen, where the card itself is not tappable.
class CommunityPostCard extends StatelessWidget {
  final CommunityPost post;
  final VoidCallback? onTap;
  final VoidCallback onLike;
  final VoidCallback? onComment;

  /// Shown when set; the post screen shares from its app bar instead.
  final VoidCallback? onShare;
  final VoidCallback? onAuthorTap;

  /// Shown in the post's menu when set (the author's own posts).
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool detailed;

  const CommunityPostCard({
    super.key,
    required this.post,
    this.onTap,
    required this.onLike,
    this.onComment,
    this.onShare,
    this.onAuthorTap,
    this.onEdit,
    this.onDelete,
    this.detailed = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                post: post,
                large: detailed,
                onAuthorTap: onAuthorTap,
                onEdit: onEdit,
                onDelete: onDelete,
              ),
              if (post.text.isNotEmpty) ...[
                SizedBox(height: detailed ? 14 : 12),
                Text(
                  post.text,
                  // The feed stays scannable; the post screen shows it all.
                  maxLines: detailed ? null : 10,
                  overflow: detailed ? null : TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLg.copyWith(
                    color: tokens.textPrimary,
                    fontSize: detailed ? 16 : 15,
                    height: detailed ? 1.6 : 1.55,
                  ),
                ),
              ],
              if (post.imageUrl != null) ...[
                SizedBox(height: detailed ? 14 : 12),
                AppNetworkImage(
                  url: post.imageUrl,
                  height: detailed ? 220 : 190,
                  width: double.infinity,
                  fallbackIcon: Icons.landscape_rounded,
                  borderRadius: BorderRadius.circular(detailed ? 22 : 18),
                ),
              ],
            ],
          ),
        ),
        // The buttons carry their own 8 px padding, so their icons line up
        // with the text above.
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Row(
            children: [
              _PostAction(
                icon: post.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                label: '${post.likeCount}',
                semanticLabel: post.isLiked ? 'Unlike, ${post.likeCount} likes' : 'Like, ${post.likeCount} likes',
                liked: post.isLiked,
                onTap: onLike,
              ),
              _PostAction(
                icon: Icons.chat_bubble_outline_rounded,
                label: '${post.commentCount}',
                semanticLabel: '${post.commentCount} comments',
                onTap: onComment,
              ),
              const Spacer(),
              if (onShare != null)
                _PostAction(
                  icon: Icons.share_outlined,
                  label: 'Share',
                  semanticLabel: 'Share post',
                  onTap: onShare,
                ),
            ],
          ),
        ),
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
      ),
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class _Header extends StatelessWidget {
  final CommunityPost post;
  final bool large;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _Header({required this.post, required this.large, this.onAuthorTap, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: onAuthorTap != null,
            label: '${post.userName}, ${post.time.timeAgo}',
            onTap: onAuthorTap,
            excludeSemantics: true,
            child: InkWell(
              onTap: onAuthorTap,
              borderRadius: BorderRadius.circular(14),
              child: Row(
                children: [
                  AppAvatar(imageUrl: post.userAvatarUrl, name: post.userName, size: large ? 46 : 42),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleMd.copyWith(
                            color: tokens.textPrimary,
                            fontSize: large ? 15.5 : 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          post.time.timeAgo,
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (onEdit != null || onDelete != null) _PostMenu(onEdit: onEdit, onDelete: onDelete),
      ],
    );
  }
}

/// The "…" menu on the author's own posts.
class _PostMenu extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _PostMenu({this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final danger = isDark ? AppColors.error : AppColors.errorDark;
    return SizedBox(
      width: 40,
      height: 40,
      child: PopupMenuButton<VoidCallback>(
        tooltip: 'Post options',
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        icon: Icon(Icons.more_horiz_rounded, color: tokens.textMuted, size: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          if (onEdit != null)
            PopupMenuItem(
              value: onEdit,
              height: 46,
              child: _MenuRow(icon: Icons.edit_outlined, label: 'Edit', color: tokens.textPrimary),
            ),
          if (onDelete != null)
            PopupMenuItem(
              value: onDelete,
              height: 46,
              child: _MenuRow(icon: Icons.delete_outline_rounded, label: 'Delete', color: danger),
            ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MenuRow({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 12),
        Text(label, style: AppTextStyles.labelLg.copyWith(color: color, fontSize: 15, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// Like, comments and share: 42 px tall so they are easy to hit.
class _PostAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final String semanticLabel;
  final bool liked;
  final VoidCallback? onTap;

  const _PostAction({
    required this.icon,
    required this.label,
    required this.semanticLabel,
    this.liked = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // The heart is the bright red; its count uses the deeper shade so the
    // number still reads (AA) on white.
    final textColor = liked ? (isDark ? AppColors.error : AppColors.errorDark) : tokens.textSecondary;
    final iconColor = liked ? AppColors.error : tokens.textSecondary;
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 42, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTextStyles.labelLg.copyWith(color: textColor, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
