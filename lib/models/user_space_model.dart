/// 用户空间信息
class UserSpace {
  final String userId;
  final String userName;
  final String avatar;
  final String? bio;              // 个人简介
  final int followerCount;         // 粉丝数
  final int followingCount;        // 关注数
  final int postCount;             // 帖子数
  final int liveCount;            // 直播场次
  final bool isFollowing;         // 当前用户是否关注了此人
  final LiveStatus? currentLive;  // 当前直播状态
  final DateTime? createdAt;      // 注册时间

  const UserSpace({
    required this.userId,
    required this.userName,
    required this.avatar,
    this.bio,
    this.followerCount = 0,
    this.followingCount = 0,
    this.postCount = 0,
    this.liveCount = 0,
    this.isFollowing = false,
    this.currentLive,
    this.createdAt,
  });

  bool get isLive => currentLive != null;

  UserSpace copyWith({
    String? userId,
    String? userName,
    String? avatar,
    String? bio,
    int? followerCount,
    int? followingCount,
    int? postCount,
    int? liveCount,
    bool? isFollowing,
    LiveStatus? currentLive,
    DateTime? createdAt,
  }) {
    return UserSpace(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      followerCount: followerCount ?? this.followerCount,
      followingCount: followingCount ?? this.followingCount,
      postCount: postCount ?? this.postCount,
      liveCount: liveCount ?? this.liveCount,
      isFollowing: isFollowing ?? this.isFollowing,
      currentLive: currentLive ?? this.currentLive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userName': userName,
        'avatar': avatar,
        'bio': bio,
        'followerCount': followerCount,
        'followingCount': followingCount,
        'postCount': postCount,
        'liveCount': liveCount,
        'isFollowing': isFollowing,
        'currentLive': currentLive?.toJson(),
        'createdAt': createdAt?.toIso8601String(),
      };

  factory UserSpace.fromJson(Map<String, dynamic> json) {
    return UserSpace(
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      avatar: json['avatar'] as String,
      bio: json['bio'] as String?,
      followerCount: json['followerCount'] as int? ?? 0,
      followingCount: json['followingCount'] as int? ?? 0,
      postCount: json['postCount'] as int? ?? 0,
      liveCount: json['liveCount'] as int? ?? 0,
      isFollowing: json['isFollowing'] as bool? ?? false,
      currentLive: json['currentLive'] != null
          ? LiveStatus.fromJson(json['currentLive'] as Map<String, dynamic>)
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
    );
  }
}

/// 当前直播状态
class LiveStatus {
  final String roomId;
  final String title;
  final String coverUrl;
  final LiveType liveType;
  final int viewerCount;
  final DateTime startedAt;

  const LiveStatus({
    required this.roomId,
    required this.title,
    required this.coverUrl,
    required this.liveType,
    this.viewerCount = 0,
    required this.startedAt,
  });

  Duration get duration => DateTime.now().difference(startedAt);

  String get durationText {
    final d = duration;
    if (d.inHours > 0) {
      return '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    }
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'title': title,
        'coverUrl': coverUrl,
        'liveType': liveType.name,
        'viewerCount': viewerCount,
        'startedAt': startedAt.toIso8601String(),
      };

  factory LiveStatus.fromJson(Map<String, dynamic> json) {
    return LiveStatus(
      roomId: json['roomId'] as String,
      title: json['title'] as String,
      coverUrl: json['coverUrl'] as String,
      liveType: LiveType.values.firstWhere(
        (e) => e.name == json['liveType'],
        orElse: () => LiveType.voice,
      ),
      viewerCount: json['viewerCount'] as int? ?? 0,
      startedAt: DateTime.parse(json['startedAt'] as String),
    );
  }
}

/// 直播类型
enum LiveType {
  voice,
  video,
}
