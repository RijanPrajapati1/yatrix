import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../community/domain/entities/community_post.dart';
import 'superadmin_row.dart';

class SuperadminPostRow extends StatelessWidget {
  final CommunityPost post;
  final VoidCallback onDelete;

  const SuperadminPostRow({super.key, required this.post, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final meta = AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5);
    return SuperadminRowCard(
      alignTop: true,
      leading: AppAvatar(imageUrl: post.userAvatarUrl, name: post.userName, size: 44),
      title: post.userName,
      meta: post.time.timeAgo,
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            post.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.favorite_outline_rounded, size: 14, color: tokens.textMuted),
              const SizedBox(width: 4),
              Text('${post.likeCount}', style: meta),
              const SizedBox(width: 12),
              Icon(Icons.mode_comment_outlined, size: 14, color: tokens.textMuted),
              const SizedBox(width: 4),
              Text('${post.commentCount}', style: meta),
            ],
          ),
        ],
      ),
      actions: [
        SuperadminActionButton(icon: Icons.delete_outline_rounded, tooltip: 'Delete post', onPressed: onDelete),
      ],
    );
  }
}
