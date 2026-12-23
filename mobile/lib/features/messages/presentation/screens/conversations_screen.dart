import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../utils/error_message.dart';
import '../providers/message_providers.dart';
import '../widgets/conversation_tile.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../domain/entities/conversation.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationsAsync = ref.watch(conversationsProvider);
    final unread = ref.watch(totalUnreadMessagesProvider);
    final myId = ref.watch(currentUserIdProvider);

    return BrandScaffold(
      title: 'Messages',
      subtitle: unread > 0 ? '$unread unread' : null,
      // The inbox is one card tucked into the curve, rows divided inside it.
      body: AsyncListView<List<Conversation>>(
        value: conversationsAsync.whenData((list) => list.isEmpty ? const [] : [list]),
        skeletonItem: (i) => [for (var j = 0; j < 6; j++) Conversation.skeleton(id: 'skeleton-$j')],
        skeletonCount: 1,
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 24),
        itemBuilder: (context, conversations) => _InboxCard(
          children: [
            for (final conversation in conversations)
              ConversationTile(
                key: ValueKey(conversation.id),
                conversation: conversation,
                lastFromMe: myId.isNotEmpty && conversation.lastMessageSenderId == myId,
                onTap: () => context.push(RouteNames.conversationPath(conversation.id)),
              ),
          ],
        ),
        empty: const EmptyState(
          icon: Icons.chat_bubble_outline,
          title: 'No conversations yet',
          message: 'Messages with ride organizers and riders will show up here.',
        ),
        errorText: errorMessage,
        onRetry: () => ref.invalidate(conversationsProvider),
        onRefresh: () async {
          ref.invalidate(unreadMessagesCountProvider);
          ref.invalidate(conversationsProvider);
          await ref.read(conversationsProvider.future);
        },
      ),
    );
  }
}

/// A large card holding the inbox rows, divided under the text.
class _InboxCard extends StatelessWidget {
  final List<Widget> children;

  const _InboxCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: 82, endIndent: 16, color: tokens.divider),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
