import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../utils/error_message.dart';
import '../providers/message_providers.dart';
import '../../../../shared/widgets/composer_bar.dart';
import '../widgets/message_bubble.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;

  const ChatScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // Loading the messages already marks the chat read on the server; this
    // makes sure the inbox badges refresh once we're in.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(messageActionsControllerProvider).markRead(widget.conversationId);
      } catch (_) {
        // Not worth bothering the rider about; the next inbox refresh catches up.
      }
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _textController.clear();
    try {
      await ref.read(messageActionsControllerProvider).sendMessage(conversationId: widget.conversationId, text: text);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      // Give the text back so the rider can retry.
      if (_textController.text.isEmpty) _textController.text = text;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(conversationMessagesProvider(widget.conversationId));
    final conversation = ref.watch(conversationProvider(widget.conversationId)).value;

    return BrandScaffold(
      titleWidget: _ChatTitle(
        name: conversation?.userName ?? 'Conversation',
        avatarUrl: conversation?.userAvatarUrl,
        onTap: conversation == null ? null : () => context.push(RouteNames.userProfilePath(conversation.userId)),
      ),
      actions: [
        BrandBarButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () => ref.read(messageActionsControllerProvider).refreshConversation(widget.conversationId),
        ),
      ],
      // A thread has no card to tuck; it starts just below the curve.
      tuck: false,
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => const LoadingWidget(),
              error: (e, st) => AppErrorWidget(
                message: errorMessage(e),
                onRetry: () => ref.invalidate(conversationMessagesProvider(widget.conversationId)),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return const EmptyState(
                    icon: Icons.waving_hand_outlined,
                    title: 'Say hello!',
                    message: 'This is the start of your conversation.',
                  );
                }
                _scrollToBottom();
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final previous = index > 0 ? messages[index - 1] : null;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (previous == null || !_sameDay(previous.sentAt, message.sentAt))
                          _DayLabel(label: message.sentAt.relativeDayLabel)
                        else
                          // Tighter within a run from the same sender.
                          SizedBox(height: previous.isMe == message.isMe ? 4 : 12),
                        MessageBubble(message: message),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          ComposerBar(
            controller: _textController,
            hintText: 'Type a message…',
            maxLines: 4,
            sending: _sending,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

/// The other rider in the app bar; opens their profile.
class _ChatTitle extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final VoidCallback? onTap;

  const _ChatTitle({required this.name, this.avatarUrl, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: onTap == null ? name : '$name, view profile',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                ),
                child: AppAvatar(imageUrl: avatarUrl, name: name, size: 38),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.headlineMd.copyWith(
                    color: Colors.white,
                    fontSize: 18,
                    letterSpacing: -0.3,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Today", "Yesterday" or the date between messages of different days.
class _DayLabel extends StatelessWidget {
  final String label;

  const _DayLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Text(
        label.toUpperCase(),
        textAlign: TextAlign.center,
        style: AppTextStyles.caption.copyWith(
          color: tokens.textMuted,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
