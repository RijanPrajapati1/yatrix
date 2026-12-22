import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/composer_bar.dart';
import '../../domain/entities/comment.dart';
import '../providers/community_providers.dart';
import '../widgets/comment_tile.dart';
import '../widgets/community_action_helpers.dart';
import '../widgets/community_post_card.dart';
import '../widgets/post_composer_sheet.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  final String postId;

  const PostDetailScreen({super.key, required this.postId});

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final ok = await runCommunityAction(
      context,
      () => ref.read(communityActionsControllerProvider).addComment(postId: widget.postId, text: text),
    );
    if (ok) _commentController.clear();
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _deletePost(String postId) async {
    if (!await confirmCommunityDelete(context, what: 'post')) return;
    if (!mounted) return;
    final ok = await runCommunityAction(context, () => ref.read(communityActionsControllerProvider).deletePost(postId));
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(communityPostProvider(widget.postId));
    final commentsAsync = ref.watch(postCommentsProvider(widget.postId));
    final actions = ref.read(communityActionsControllerProvider);
    final post = postAsync.valueOrNull;

    return BrandScaffold(
      title: 'Post',
      subtitle: post?.userName,
      actions: [
        if (post != null)
          BrandBarButton(
            icon: Icons.share_outlined,
            tooltip: 'Share post',
            onPressed: () => copyPostToClipboard(context, post),
          ),
      ],
      body: Column(
        children: [
          Expanded(
            child: postAsync.when(
              loading: () => const LoadingWidget(),
              error: (e, st) => AppErrorWidget(
                message: e.toString(),
                onRetry: () => ref.invalidate(communityPostProvider(widget.postId)),
              ),
              data: (post) => RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(communityPostProvider(widget.postId));
                  ref.invalidate(postCommentsProvider(widget.postId));
                  await ref.read(postCommentsProvider(widget.postId).future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // No top padding: the post tucks into the curve.
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  children: [
                    CommunityPostCard(
                      post: post,
                      detailed: true,
                      onLike: () => runCommunityAction(
                        context,
                        () => actions.toggleLike(post.id, isCurrentlyLiked: post.isLiked),
                      ),
                      // Jumps to the comment box below.
                      onComment: () => _commentFocus.requestFocus(),
                      onAuthorTap: () => context.push(RouteNames.userProfilePath(post.userId)),
                      onEdit: post.isMine ? () => showPostComposerSheet(context, post: post) : null,
                      onDelete: post.isMine ? () => _deletePost(post.id) : null,
                    ),
                    const SizedBox(height: 22),
                    _CommentsHeader(count: post.commentCount),
                    const SizedBox(height: 14),
                    commentsAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: LoadingWidget(),
                      ),
                      error: (e, st) => AppErrorWidget(
                        message: e.toString(),
                        onRetry: () => ref.invalidate(postCommentsProvider(widget.postId)),
                      ),
                      data: (comments) {
                        if (comments.isEmpty) return const _NoComments();
                        return Column(
                          children: [
                            for (final c in comments) ...[
                              CommentTile(
                                comment: c,
                                onLike: () => runCommunityAction(context, () => actions.toggleCommentLike(c)),
                                // The comment's author and the post's author may delete it.
                                onDelete: c.isMine || post.isMine ? () => _deleteComment(c) : null,
                              ),
                              const SizedBox(height: 10),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (post != null)
            ComposerBar(
              controller: _commentController,
              focusNode: _commentFocus,
              hintText: 'Add a comment…',
              maxLength: 1000,
              maxLines: 4,
              sending: _submitting,
              onSend: _submitComment,
            ),
        ],
      ),
    );
  }

  Future<void> _deleteComment(Comment comment) async {
    if (!await confirmCommunityDelete(context, what: 'comment')) return;
    if (mounted) {
      await runCommunityAction(context, () => ref.read(communityActionsControllerProvider).deleteComment(comment));
    }
  }
}

class _CommentsHeader extends StatelessWidget {
  final int count;

  const _CommentsHeader({required this.count});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          'Comments',
          style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
        ),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Text('$count', style: AppTextStyles.labelLg.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }
}

/// A quiet inline prompt; a full-page empty state would dwarf the post.
class _NoComments extends StatelessWidget {
  const _NoComments();

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tokens.primaryLight, borderRadius: BorderRadius.circular(14)),
            child: Icon(
              Icons.mode_comment_outlined,
              size: 21,
              color: isDark ? AppColors.primaryBright : AppColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No comments yet',
                  style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Be the first to share your thoughts.',
                  style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
