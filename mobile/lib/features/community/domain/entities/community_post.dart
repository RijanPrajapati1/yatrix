import 'package:skeletonizer/skeletonizer.dart' show BoneMock;

class CommunityPost {
  final String id;
  final String userId;
  final String userName;
  final String userAvatarUrl;
  final DateTime time;
  final String text;
  final String? imageUrl;
  final int likeCount;
  final int commentCount;
  final bool isLiked;

  /// Whether the signed-in user wrote this post (can edit/delete it).
  final bool isMine;

  const CommunityPost({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userAvatarUrl,
    required this.time,
    required this.text,
    this.imageUrl,
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.isMine = false,
  });

  /// Placeholder shown while the feed loads (see `AsyncListView`).
  factory CommunityPost.skeleton({String id = 'skeleton'}) => CommunityPost(
        id: id,
        userId: '',
        userName: BoneMock.name,
        userAvatarUrl: '',
        time: DateTime(2030),
        text: BoneMock.paragraph,
        likeCount: 12,
        commentCount: 4,
      );

  CommunityPost copyWith({
    int? likeCount,
    int? commentCount,
    bool? isLiked,
  }) {
    return CommunityPost(
      id: id,
      userId: userId,
      userName: userName,
      userAvatarUrl: userAvatarUrl,
      time: time,
      text: text,
      imageUrl: imageUrl,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isMine: isMine,
    );
  }
}
