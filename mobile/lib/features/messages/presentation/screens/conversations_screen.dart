import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../shared/layouts/app_scaffold.dart';
import '../../../../shared/widgets/empty_state.dart';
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

    return AppScaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: AsyncListView<Conversation>(
        value: conversationsAsync,
        skeletonItem: (i) => Conversation.skeleton(id: 'skeleton-$i'),
        padding: EdgeInsets.zero,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
        itemBuilder: (context, conversation) => ConversationTile(
          conversation: conversation,
          onTap: () => context.push(RouteNames.conversationPath(conversation.id)),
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
