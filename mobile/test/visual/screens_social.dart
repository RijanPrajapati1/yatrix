import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/core/enums/notification_type.dart';
import 'package:yatrix/features/authentication/presentation/providers/auth_providers.dart';
import 'package:yatrix/features/community/domain/entities/comment.dart';
import 'package:yatrix/features/community/domain/entities/community_post.dart';
import 'package:yatrix/features/community/presentation/providers/community_providers.dart';
import 'package:yatrix/features/community/presentation/screens/community_screen.dart';
import 'package:yatrix/features/community/presentation/screens/post_detail_screen.dart';
import 'package:yatrix/features/community/presentation/widgets/post_composer_sheet.dart';
import 'package:yatrix/features/messages/domain/entities/conversation.dart';
import 'package:yatrix/features/messages/domain/entities/message.dart';
import 'package:yatrix/features/messages/domain/repositories/message_repository.dart';
import 'package:yatrix/features/messages/presentation/providers/message_providers.dart';
import 'package:yatrix/features/messages/presentation/screens/chat_screen.dart';
import 'package:yatrix/features/messages/presentation/screens/conversations_screen.dart';
import 'package:yatrix/features/notifications/domain/entities/notification_item.dart';
import 'package:yatrix/features/notifications/presentation/providers/notification_providers.dart';
import 'package:yatrix/features/notifications/presentation/screens/notifications_screen.dart';

import 'screens.dart';

/// A screen pushed on top of another, so its app bar shows a back button.
Widget _pushed(Widget screen) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        MaterialPageRoute<void>(builder: (_) => screen),
      ],
    );

DateTime _ago({int days = 0, int hours = 0, int minutes = 0}) =>
    DateTime.now().subtract(Duration(days: days, hours: hours, minutes: minutes));

final _feed = [
  CommunityPost(
    id: 'p1',
    userId: 'u1',
    userName: 'Sita Rai',
    userAvatarUrl: '',
    time: _ago(hours: 2),
    text: 'Caught the sunrise over Langtang from the Nagarkot tower. 32 km and worth every climb. '
        'Thanks to everyone who waited at the top!',
    imageUrl: '',
    likeCount: 48,
    commentCount: 12,
  ),
  CommunityPost(
    id: 'p2',
    userId: 'me',
    userName: 'Aarav Shrestha',
    userAvatarUrl: '',
    time: _ago(hours: 5),
    text: 'Ring Road spin is on for Saturday. Easy pace, coffee stop at Kalanki. All levels welcome.',
    likeCount: 17,
    commentCount: 4,
    isLiked: true,
    isMine: true,
  ),
  CommunityPost(
    id: 'p3',
    userId: 'u3',
    userName: 'Kiran Thapa',
    userAvatarUrl: '',
    time: _ago(days: 1),
    text: 'Great turnout at the Kakani meetup, 18 bikes! Next stop: Daman on New Year.',
    likeCount: 61,
    commentCount: 15,
  ),
];

final _comments = [
  Comment(
    id: 'c1',
    postId: 'p1',
    userId: 'u4',
    userName: 'Pemba Sherpa',
    userAvatarUrl: '',
    text: 'That sky! Worth waking up at 4.',
    time: _ago(hours: 1),
    likeCount: 6,
    isLiked: true,
  ),
  Comment(
    id: 'c2',
    postId: 'p1',
    userId: 'u3',
    userName: 'Kiran Thapa',
    userAvatarUrl: '',
    text: 'Next time I am bringing a thermos for everyone.',
    time: _ago(hours: 1),
    likeCount: 3,
  ),
  Comment(
    id: 'c3',
    postId: 'p1',
    userId: 'me',
    userName: 'Aarav Shrestha',
    userAvatarUrl: '',
    text: 'Was it cold at the top? Planning to join the next one.',
    time: _ago(minutes: 40),
    likeCount: 1,
    isMine: true,
  ),
];

List<Override> _postOverrides({List<Comment>? comments, CommunityPost? post}) => [
      communityPostProvider.overrideWith((ref, id) async => post ?? _feed.first),
      postCommentsProvider.overrideWith((ref, id) async => comments ?? _comments),
    ];

final _conversations = [
  Conversation(
    id: 'c1',
    userId: 'u1',
    userName: 'Sita Rai',
    userAvatarUrl: '',
    lastMessage: 'Meet at the gate, 4:45. I will approve you now.',
    lastMessageTime: _ago(minutes: 12),
    lastMessageSenderId: 'u1',
    unreadCount: 2,
  ),
  Conversation(
    id: 'c2',
    userId: 'u4',
    userName: 'Pemba Sherpa',
    userAvatarUrl: '',
    lastMessage: 'The Shivapuri trail is muddy, take the other side',
    lastMessageTime: _ago(hours: 3),
    lastMessageSenderId: 'u4',
  ),
  Conversation(
    id: 'c3',
    userId: 'u3',
    userName: 'Kiran Thapa',
    userAvatarUrl: '',
    lastMessage: 'See you at Balaju Chowk',
    lastMessageTime: _ago(days: 1),
    lastMessageSenderId: 'me',
  ),
  Conversation(
    id: 'c4',
    userId: 'u5',
    userName: 'Anjali Karki',
    userAvatarUrl: '',
    lastMessage: 'Thanks for the spare tube!',
    lastMessageTime: _ago(days: 3),
    lastMessageSenderId: 'u5',
  ),
  Conversation(
    id: 'c5',
    userId: 'u6',
    userName: 'Bikash Gurung',
    userAvatarUrl: '',
    lastMessage: 'Is a hybrid okay for the Nagarkot climb or should I borrow a road bike?',
    lastMessageTime: _ago(days: 12),
    lastMessageSenderId: 'me',
  ),
];

final _messages = [
  Message(
    id: 'm0',
    conversationId: 'c1',
    senderId: 'u1',
    text: 'Hi! Thanks for the ride last week.',
    sentAt: _ago(days: 1, hours: 2),
    isMe: false,
  ),
  Message(id: 'm00', conversationId: 'c1', senderId: 'me', text: 'Anytime', sentAt: _ago(days: 1, hours: 1), isMe: true),
  Message(
    id: 'm1',
    conversationId: 'c1',
    senderId: 'u1',
    text: 'Namaste! Saw your request for Saturday. Have you done the Nagarkot climb before?',
    sentAt: _ago(minutes: 30),
    isMe: false,
  ),
  Message(
    id: 'm2',
    conversationId: 'c1',
    senderId: 'me',
    text: 'Once, last spring. Is a hybrid bike okay for this route?',
    sentAt: _ago(minutes: 26),
    isMe: true,
  ),
  Message(
    id: 'm3',
    conversationId: 'c1',
    senderId: 'u1',
    text: 'Yes, the road is paved all the way. Bring lights, we leave in the dark.',
    sentAt: _ago(minutes: 13),
    isMe: false,
  ),
  Message(
    id: 'm4',
    conversationId: 'c1',
    senderId: 'u1',
    text: 'Meet at the gate, 4:45. I will approve you now.',
    sentAt: _ago(minutes: 12),
    isMe: false,
  ),
];

/// Answers the chat's mark-read call without a network.
class _FakeMessages implements MessageRepository {
  final List<Message> messages;

  _FakeMessages(this.messages);

  @override
  Future<List<Conversation>> getConversations() async => _conversations;
  @override
  Future<Conversation> getConversation(String conversationId) async => _conversations.first;
  @override
  Future<int> getUnreadCount() async => 2;
  @override
  Future<List<Message>> getMessages(String conversationId) async => messages;
  @override
  Future<Message> sendMessage({required String conversationId, required String text}) async => messages.last;
  @override
  Future<void> markRead(String conversationId) async {}
  @override
  Future<Conversation> getOrCreateConversationWith({
    required String userId,
    required String userName,
    required String userAvatarUrl,
  }) async =>
      _conversations.first;
}

List<Override> _chatOverrides(List<Message> messages) => [
      messageRepositoryProvider.overrideWithValue(_FakeMessages(messages)),
      conversationMessagesProvider.overrideWith((ref, id) async => messages),
      conversationProvider.overrideWith((ref, id) async => _conversations.first),
    ];

NotificationItem _n(String id, NotificationType type, String title, String description, DateTime time,
        {String? actor, bool read = false}) =>
    NotificationItem(
      id: id,
      type: type,
      title: title,
      description: description,
      time: time,
      isRead: read,
      actorName: actor,
      actorId: actor == null ? null : 'a$id',
    );

final _notifications = [
  _n('1', NotificationType.newRideRequest, 'New join request', 'Bikash Gurung wants to join Nagarkot Sunrise Ride.',
      _ago(minutes: 5), actor: 'Bikash Gurung'),
  _n('2', NotificationType.requestApproved, 'Request approved',
      'Sita Rai approved your request to join Champadevi Day Hike.', _ago(hours: 1), actor: 'Sita Rai'),
  _n('3', NotificationType.newMessage, 'New message', 'Pemba Sherpa sent you a message.', _ago(hours: 2),
      actor: 'Pemba Sherpa'),
  _n('4', NotificationType.comment, 'New comment', 'Kiran Thapa commented on your post: "Count me in!"',
      _ago(minutes: 1), actor: 'Kiran Thapa', read: true),
  _n('5', NotificationType.newFollower, 'New follower', 'Anjali Karki started following you.', _ago(days: 1),
      actor: 'Anjali Karki', read: true),
  _n('6', NotificationType.requestDeclined, 'Request declined',
      'Your request to join Mustang Road Ride was declined — Ride is full.', _ago(days: 2), read: true),
  _n('7', NotificationType.announcement, 'Winter safety tips', 'Carry front and rear lights on early rides.',
      _ago(days: 3), read: true),
];

List<Override> _notificationOverrides(List<NotificationItem> items) => [
      notificationsProvider.overrideWith(
        (ref) async => NotificationFeed(items: items, unreadCount: items.where((n) => !n.isRead).length),
      ),
    ];

/// The composer, drawn as the open sheet over a dimmed page.
Widget _sheet(Widget sheet) => Builder(
      builder: (context) {
        final theme = Theme.of(context).bottomSheetTheme;
        return Scaffold(
          backgroundColor: Colors.black54,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: theme.backgroundColor,
              shape: theme.shape,
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 22,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: theme.dragHandleColor,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  sheet,
                ],
              ),
            ),
          ),
        );
      },
    );

final _social = [
  currentUserIdProvider.overrideWithValue('me'),
  communityPostsProvider.overrideWith((ref) async => _feed),
];

/// Screenshots for this feature group; see screenshots_test.dart.
final socialScreens = <String, ShotSpec>{
  'social_community': ShotSpec(() => tab(const CommunityScreen(), 2), overrides: _social),
  'social_community_long': ShotSpec(() => tab(const CommunityScreen(), 2), overrides: _social, height: 1500),
  'social_community_dark': ShotSpec(() => tab(const CommunityScreen(), 2), overrides: _social, dark: true),
  'social_community_empty': ShotSpec(
    () => tab(const CommunityScreen(), 2),
    overrides: [communityPostsProvider.overrideWith((ref) async => <CommunityPost>[])],
  ),
  'social_community_loading': ShotSpec(
    () => tab(const CommunityScreen(), 2),
    overrides: [communityPostsProvider.overrideWith((ref) => Completer<List<CommunityPost>>().future)],
  ),
  'social_composer_new': ShotSpec(() => _sheet(const PostComposerSheet())),
  'social_composer_edit': ShotSpec(() => _sheet(PostComposerSheet(post: _feed.first))),
  'social_composer_dark': ShotSpec(() => _sheet(PostComposerSheet(post: _feed.first)), dark: true),
  'social_post': ShotSpec(() => _pushed(const PostDetailScreen(postId: 'p1')), overrides: [..._social, ..._postOverrides()]),
  'social_post_long': ShotSpec(
    () => _pushed(const PostDetailScreen(postId: 'p1')),
    overrides: [..._social, ..._postOverrides()],
    height: 1300,
  ),
  'social_post_mine_empty': ShotSpec(
    () => _pushed(const PostDetailScreen(postId: 'p2')),
    overrides: [..._social, ..._postOverrides(post: _feed[1], comments: const [])],
  ),
  'social_post_dark': ShotSpec(
    () => _pushed(const PostDetailScreen(postId: 'p1')),
    overrides: [..._social, ..._postOverrides()],
    dark: true,
  ),
  'social_conversations': ShotSpec(
    () => _pushed(const ConversationsScreen()),
    overrides: [..._social, conversationsProvider.overrideWith((ref) async => _conversations)],
  ),
  'social_conversations_dark': ShotSpec(
    () => _pushed(const ConversationsScreen()),
    overrides: [..._social, conversationsProvider.overrideWith((ref) async => _conversations)],
    dark: true,
  ),
  'social_conversations_empty': ShotSpec(
    () => _pushed(const ConversationsScreen()),
    overrides: [
      ..._social,
      conversationsProvider.overrideWith((ref) async => <Conversation>[]),
      totalUnreadMessagesProvider.overrideWithValue(0),
    ],
  ),
  'social_chat': ShotSpec(() => _pushed(const ChatScreen(conversationId: 'c1')), overrides: [..._social, ..._chatOverrides(_messages)]),
  'social_chat_dark': ShotSpec(
    () => _pushed(const ChatScreen(conversationId: 'c1')),
    overrides: [..._social, ..._chatOverrides(_messages)],
    dark: true,
  ),
  'social_chat_empty': ShotSpec(
    () => _pushed(const ChatScreen(conversationId: 'c1')),
    overrides: [..._social, ..._chatOverrides(const [])],
  ),
  'social_notifications': ShotSpec(
    () => _pushed(const NotificationsScreen()),
    overrides: [..._social, ..._notificationOverrides(_notifications)],
  ),
  'social_notifications_dark': ShotSpec(
    () => _pushed(const NotificationsScreen()),
    overrides: [..._social, ..._notificationOverrides(_notifications)],
    dark: true,
  ),
  'social_notifications_empty': ShotSpec(
    () => _pushed(const NotificationsScreen()),
    overrides: [..._social, ..._notificationOverrides(const [])],
  ),
};
