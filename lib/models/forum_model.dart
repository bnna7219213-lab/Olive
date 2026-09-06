class ForumPost {
  final int id;
  final int userId;
  final String authorNickname;
  final String? authorAvatar;
  final String title;
  final String content;
  final String category;
  final List<String> imageUrls;
  final String status;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final int? reward;
  final bool isPinned;
  final bool isEssence;
  final bool isLiked;
  final bool isCollected;
  final DateTime createdAt;
  final DateTime? updatedAt;

  // 圈层字段（V5）
  final String? circleId;
  final String? visibility;
  final bool masked;
  final String? maskReason;

  ForumPost({
    required this.id,
    required this.userId,
    required this.authorNickname,
    this.authorAvatar,
    required this.title,
    required this.content,
    required this.category,
    this.imageUrls = const [],
    required this.status,
    this.viewCount = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.reward,
    this.isPinned = false,
    this.isEssence = false,
    this.isLiked = false,
    this.isCollected = false,
    required this.createdAt,
    this.updatedAt,
    this.circleId,
    this.visibility,
    this.masked = false,
    this.maskReason,
  });

  factory ForumPost.fromJson(Map<String, dynamic> json) {
    return ForumPost(
      id: json['id'] ?? 0,
      userId: json['userId'] ?? 0,
      authorNickname: json['authorNickname'] ?? '未知用户',
      authorAvatar: json['authorAvatar'],
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      category: json['category'] ?? 'TALK',
      imageUrls: List<String>.from(json['imageUrls'] ?? []),
      status: json['status'] ?? 'NORMAL',
      viewCount: json['viewCount'] ?? 0,
      likeCount: json['likeCount'] ?? 0,
      commentCount: json['commentCount'] ?? 0,
      reward: json['reward'],
      isPinned: json['isPinned'] ?? false,
      isEssence: json['isEssence'] ?? false,
      isLiked: json['isLiked'] ?? false,
      isCollected: json['isCollected'] ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt']) : null,
      circleId: json['circleId'] as String?,
      visibility: json['visibility'] as String?,
      masked: json['masked'] as bool? ?? false,
      maskReason: json['maskReason'] as String?,
    );
  }

  ForumPost copyWith({
    int? id,
    int? userId,
    String? authorNickname,
    String? authorAvatar,
    String? title,
    String? content,
    String? category,
    List<String>? imageUrls,
    String? status,
    int? viewCount,
    int? likeCount,
    int? commentCount,
    int? reward,
    bool? isPinned,
    bool? isEssence,
    bool? isLiked,
    bool? isCollected,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? circleId,
    String? visibility,
    bool? masked,
    String? maskReason,
  }) {
    return ForumPost(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      authorNickname: authorNickname ?? this.authorNickname,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      title: title ?? this.title,
      content: content ?? this.content,
      category: category ?? this.category,
      imageUrls: imageUrls ?? this.imageUrls,
      status: status ?? this.status,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      reward: reward ?? this.reward,
      isPinned: isPinned ?? this.isPinned,
      isEssence: isEssence ?? this.isEssence,
      isLiked: isLiked ?? this.isLiked,
      isCollected: isCollected ?? this.isCollected,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      circleId: circleId ?? this.circleId,
      visibility: visibility ?? this.visibility,
      masked: masked ?? this.masked,
      maskReason: maskReason ?? this.maskReason,
    );
  }

  String get categoryLabel {
    switch (category) {
      case 'LIFE':
        return '生活';
      case 'TECH':
        return '技术';
      case 'GAME':
        return '游戏';
      case 'TALK':
        return '闲聊';
      case 'ANNOUNCEMENT':
        return '公告';
      default:
        return '闲聊';
    }
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inDays > 0) return '${diff.inDays}天前';
    if (diff.inHours > 0) return '${diff.inHours}小时前';
    if (diff.inMinutes > 0) return '${diff.inMinutes}分钟前';
    return '刚刚';
  }
}

class PostComment {
  final int id;
  final int postId;
  final int userId;
  final String authorNickname;
  final String? authorAvatar;
  final int? parentId;
  final int? replyToUserId;
  final String? replyToNickname;
  final String content;
  final String status;
  final int likeCount;
  final bool isLiked;
  final DateTime createdAt;
  final List<PostComment> replies;

  PostComment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.authorNickname,
    this.authorAvatar,
    this.parentId,
    this.replyToUserId,
    this.replyToNickname,
    required this.content,
    required this.status,
    this.likeCount = 0,
    this.isLiked = false,
    required this.createdAt,
    this.replies = const [],
  });

  factory PostComment.fromJson(Map<String, dynamic> json) {
    return PostComment(
      id: json['id'] ?? 0,
      postId: json['postId'] ?? 0,
      userId: json['userId'] ?? 0,
      authorNickname: json['authorNickname'] ?? '未知用户',
      authorAvatar: json['authorAvatar'],
      parentId: json['parentId'],
      replyToUserId: json['replyToUserId'],
      replyToNickname: json['replyToNickname'],
      content: json['content'] ?? '',
      status: json['status'] ?? 'NORMAL',
      likeCount: json['likeCount'] ?? 0,
      isLiked: json['isLiked'] ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      replies: (json['replies'] as List?)?.map((e) => PostComment.fromJson(e)).toList() ?? [],
    );
  }

  PostComment copyWith({
    int? id,
    int? postId,
    int? userId,
    String? authorNickname,
    String? authorAvatar,
    int? parentId,
    int? replyToUserId,
    String? replyToNickname,
    String? content,
    String? status,
    int? likeCount,
    bool? isLiked,
    DateTime? createdAt,
    List<PostComment>? replies,
  }) {
    return PostComment(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      userId: userId ?? this.userId,
      authorNickname: authorNickname ?? this.authorNickname,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      parentId: parentId ?? this.parentId,
      replyToUserId: replyToUserId ?? this.replyToUserId,
      replyToNickname: replyToNickname ?? this.replyToNickname,
      content: content ?? this.content,
      status: status ?? this.status,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt ?? this.createdAt,
      replies: replies ?? this.replies,
    );
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inDays > 0) return '${diff.inDays}天前';
    if (diff.inHours > 0) return '${diff.inHours}小时前';
    if (diff.inMinutes > 0) return '${diff.inMinutes}分钟前';
    return '刚刚';
  }
}
