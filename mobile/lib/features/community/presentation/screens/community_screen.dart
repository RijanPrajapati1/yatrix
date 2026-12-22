import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_bottom_navigation.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../messages/presentation/providers/message_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../providers/community_providers.dart';
import '../widgets/community_action_helpers.dart';
import '../widgets/community_post_card.dart';
import '../widgets/post_composer_sheet.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../domain/entities/community_post.dart';

class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(communityPostsProvider);
    final unreadMessages = ref.watch(totalUnreadMessagesProvider);
    final actions = ref.read(communityActionsControllerProvider);

    return BrandScaffold(
      root: true,
      title: 'Community',
      subtitle: 'What riders are sharing',
      // New posts start from the composer card atop the feed (or the bar's
      // pen) rather than a FAB, which would collide with the shell's center
      // button.
      actions: [
        BrandBarButton(
          icon: Icons.chat_bubble_outline_rounded,
          tooltip: 'Messages',
          badgeCount: unreadMessages,
          onPressed: () => context.push(RouteNames.messages),
        ),
        BrandBarButton(
          icon: Icons.edit_rounded,
          tooltip: 'New post',
          primary: true,
          onPressed: () => showPostComposerSheet(context),
        ),
      ],
      body: AsyncListView<CommunityPost>(
        value: postsAsync,
        skeletonItem: (i) => CommunityPost.skeleton(id: 'skeleton-$i'),
        skeletonCount: 3,
        // No top padding: the first card tucks into the curve.
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomBarInset(context)),
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        header: const Padding(padding: EdgeInsets.only(bottom: 2), child: _ComposerPrompt()),
        itemBuilder: (context, post) => CommunityPostCard(
          post: post,
          onTap: () => context.push(RouteNames.communityPostPath(post.id)),
          onComment: () => context.push(RouteNames.communityPostPath(post.id)),
          onLike: () => runCommunityAction(
            context,
            () => actions.toggleLike(post.id, isCurrentlyLiked: post.isLiked),
          ),
          onAuthorTap: () => context.push(RouteNames.userProfilePath(post.userId)),
          onShare: () => copyPostToClipboard(context, post),
          onEdit: post.isMine ? () => showPostComposerSheet(context, post: post) : null,
          onDelete: post.isMine
              ? () async {
                  if (!await confirmCommunityDelete(context, what: 'post')) return;
                  if (context.mounted) await runCommunityAction(context, () => actions.deletePost(post.id));
                }
              : null,
        ),
        // The composer stays tucked into the curve over the empty feed too.
        empty: Column(
          children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _ComposerPrompt()),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomBarInset(context)),
                child: EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'No posts yet',
                  message: 'Ride recaps and trail updates from the community will show up here.',
                  actionLabel: 'Write the first post',
                  onAction: () => showPostComposerSheet(context),
                ),
              ),
            ),
          ],
        ),
        onRetry: () => ref.invalidate(communityPostsProvider),
        onRefresh: () async => ref.invalidate(communityPostsProvider),
      ),
    );
  }
}

/// "Share a ride recap…" card tucked into the curve atop the feed; opens the
/// composer.
class _ComposerPrompt extends ConsumerWidget {
  const _ComposerPrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.appColors;
    final me = ref.watch(currentUserProfileProvider).valueOrNull;
    return Semantics(
      button: true,
      label: 'New post. Share a ride recap or trail update',
      onTap: () => showPostComposerSheet(context),
      excludeSemantics: true,
      child: DecoratedBox(
        // The same raised look as the tucked search fields.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
          ],
        ),
        child: Material(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showPostComposerSheet(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  AppAvatar(imageUrl: me?.avatarUrl, name: me?.name ?? '', size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Share a ride recap or trail update…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLg.copyWith(color: tokens.textMuted, fontSize: 14.5),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: tokens.primaryLight, borderRadius: BorderRadius.circular(13)),
                    child: Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 21,
                      color: Theme.of(context).brightness == Brightness.dark ? AppColors.primaryBright : AppColors.primary,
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
