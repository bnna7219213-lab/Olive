import 'package:flutter/material.dart';

/// 房间角色枚举
enum RoomRole {
  /// 房主 - 拥有全部管理权限
  owner,
  /// 连麦嘉宾 - 可实时语音互动
  speaker,
  /// 普通听众 - 只能收听和发文字消息
  audience,
}

/// 房间访问权限
enum RoomAccess {
  /// 公开 - 任何人可加入
  public,
  /// 密码 - 需要密码才能加入
  password,
  /// 仅邀请 - 只能被邀请加入
  inviteOnly,
  /// 私密圈 - 仅圈内成员可见可加入
  circle;

  String get label {
    switch (this) {
      case RoomAccess.public:
        return '公开';
      case RoomAccess.password:
        return '密码';
      case RoomAccess.inviteOnly:
        return '仅邀请';
      case RoomAccess.circle:
        return '私密';
    }
  }

  IconData get icon {
    switch (this) {
      case RoomAccess.public:
        return Icons.public;
      case RoomAccess.password:
        return Icons.lock_outline;
      case RoomAccess.inviteOnly:
        return Icons.person_add_alt_1;
      case RoomAccess.circle:
        return Icons.group_work;
    }
  }

  /// 获取该权限对应的可见性级别（用于后端 visibilityLevel 字段）
  String? get visibilityLevel {
    switch (this) {
      case RoomAccess.circle:
        return 'CIRCLE_ONLY';
      default:
        return 'PUBLIC';
    }
  }
}

/// 房间麦位状态
class SeatState {
  final int index;
  final String? userId;
  final String? userName;
  final bool isMuted;
  final bool isSpeaking;

  const SeatState({
    required this.index,
    this.userId,
    this.userName,
    this.isMuted = true,
    this.isSpeaking = false,
  });

  bool get isEmpty => userId == null;
  bool get isOccupied => userId != null;

  SeatState copyWith({
    int? index,
    String? userId,
    String? userName,
    bool? isMuted,
    bool? isSpeaking,
  }) {
    return SeatState(
      index: index ?? this.index,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      isMuted: isMuted ?? this.isMuted,
      isSpeaking: isSpeaking ?? this.isSpeaking,
    );
  }

  /// 清空麦位
  SeatState clear() {
    return SeatState(index: index);
  }

  Map<String, dynamic> toJson() => {
    'index': index,
    'userId': userId,
    'userName': userName,
    'isMuted': isMuted,
    'isSpeaking': isSpeaking,
  };

  factory SeatState.fromJson(Map<String, dynamic> json) {
    return SeatState(
      index: json['index'] as int,
      userId: json['userId'] as String?,
      userName: json['userName'] as String?,
      isMuted: json['isMuted'] as bool? ?? true,
      isSpeaking: json['isSpeaking'] as bool? ?? false,
    );
  }
}

/// 房间数据模型
class Room {
  final String id;
  final String name;
  final String? tag; // 游戏类型标签
  final String ownerId;
  final String ownerName;
  final RoomAccess access;
  final String? password;
  final int maxSpeakers;
  final List<SeatState> seats;
  final List<RoomParticipant> participants;
  final DateTime createdAt;
  final bool isLive;
  
  // HLS播放相关
  final String? hlsUrl; // HLS播放地址
  final String? rtmpUrl; // RTMP推流地址
  final String? streamKey; // 流密钥
  
  // 观众统计
  final int? audienceCount; // 观众数量
  
  // 直播类型
  final String? status; // 'idle', 'preparing', 'live', 'ended'
  final String? title; // 直播标题
  final String? coverUrl; // 封面图

  // 圈层字段（V5）
  final String? circleId; // 所属圈 ID
  final String? visibilityLevel; // 可见性：CIRCLE_ONLY / CIRCLE_MASK / PUBLIC
  final bool masked; // 是否被遮罩
  final String? maskReason; // 遮罩原因
  final bool accessible; // 是否可加入

  const Room({
    required this.id,
    required this.name,
    this.tag,
    required this.ownerId,
    required this.ownerName,
    this.access = RoomAccess.public,
    this.password,
    this.maxSpeakers = 8,
    this.seats = const [],
    this.participants = const [],
    required this.createdAt,
    this.isLive = false,
    this.hlsUrl,
    this.rtmpUrl,
    this.streamKey,
    this.audienceCount,
    this.status,
    this.title,
    this.coverUrl,
    this.circleId,
    this.visibilityLevel,
    this.masked = false,
    this.maskReason,
    this.accessible = true,
  });

  /// 获取房主
  RoomParticipant get owner => participants.firstWhere(
    (p) => p.userId == ownerId,
    orElse: () => RoomParticipant(
      orderId: '',
      userId: ownerId,
      userName: ownerName,
      role: RoomRole.owner,
      joinedAt: DateTime.now(),
    ),
  );

  /// 获取所有连麦嘉宾
  List<RoomParticipant> get speakers => participants
      .where((p) => p.role == RoomRole.speaker)
      .toList();

  /// 获取所有听众
  List<RoomParticipant> get audience => participants
      .where((p) => p.role == RoomRole.audience)
      .toList();

  /// 获取空闲麦位数
  int get emptySeatCount => seats.where((s) => s.isEmpty).length;

  /// 获取已占用麦位数
  int get occupiedSeatCount => seats.where((s) => s.isOccupied).length;

  Room copyWith({
    String? id,
    String? name,
    String? tag,
    String? ownerId,
    String? ownerName,
    RoomAccess? access,
    String? password,
    int? maxSpeakers,
    List<SeatState>? seats,
    List<RoomParticipant>? participants,
    DateTime? createdAt,
    bool? isLive,
    String? hlsUrl,
    String? rtmpUrl,
    String? streamKey,
    int? audienceCount,
    String? status,
    String? title,
    String? coverUrl,
    String? circleId,
    String? visibilityLevel,
    bool? masked,
    String? maskReason,
    bool? accessible,
  }) {
    return Room(
      id: id ?? this.id,
      name: name ?? this.name,
      tag: tag ?? this.tag,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      access: access ?? this.access,
      password: password ?? this.password,
      maxSpeakers: maxSpeakers ?? this.maxSpeakers,
      seats: seats ?? this.seats,
      participants: participants ?? this.participants,
      createdAt: createdAt ?? this.createdAt,
      isLive: isLive ?? this.isLive,
      hlsUrl: hlsUrl ?? this.hlsUrl,
      rtmpUrl: rtmpUrl ?? this.rtmpUrl,
      streamKey: streamKey ?? this.streamKey,
      audienceCount: audienceCount ?? this.audienceCount,
      status: status ?? this.status,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      circleId: circleId ?? this.circleId,
      visibilityLevel: visibilityLevel ?? this.visibilityLevel,
      masked: masked ?? this.masked,
      maskReason: maskReason ?? this.maskReason,
      accessible: accessible ?? this.accessible,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tag': tag,
    'ownerId': ownerId,
    'ownerName': ownerName,
    'access': access.name,
    'password': password,
    'maxSpeakers': maxSpeakers,
    'seats': seats.map((s) => s.toJson()).toList(),
    'participants': participants.map((p) => p.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'isLive': isLive,
    'hlsUrl': hlsUrl,
    'rtmpUrl': rtmpUrl,
    'streamKey': streamKey,
    'audienceCount': audienceCount,
    'status': status,
    'title': title,
    'coverUrl': coverUrl,
    'circleId': circleId,
    'visibilityLevel': visibilityLevel,
    'masked': masked,
    'maskReason': maskReason,
    'accessible': accessible,
  };

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      name: json['name'] as String,
      tag: json['tag'] as String?,
      ownerId: json['ownerId'] as String,
      ownerName: json['ownerName'] as String,
      access: RoomAccess.values.firstWhere(
        (e) => e.name == json['access'],
        orElse: () => RoomAccess.public,
      ),
      password: json['password'] as String?,
      maxSpeakers: json['maxSpeakers'] as int? ?? 8,
      seats: (json['seats'] as List<dynamic>?)
          ?.map((s) => SeatState.fromJson(s as Map<String, dynamic>))
          .toList() ?? [],
      participants: (json['participants'] as List<dynamic>?)
          ?.map((p) => RoomParticipant.fromJson(p as Map<String, dynamic>))
          .toList() ?? [],
      createdAt: DateTime.parse(json['createdAt'] as String),
      isLive: json['isLive'] as bool? ?? false,
      hlsUrl: json['hlsUrl'] as String?,
      rtmpUrl: json['rtmpUrl'] as String?,
      streamKey: json['streamKey'] as String?,
      audienceCount: json['audienceCount'] as int?,
      status: json['status'] as String?,
      title: json['title'] as String?,
      coverUrl: json['coverUrl'] as String?,
      circleId: json['circleId'] as String?,
      visibilityLevel: json['visibilityLevel'] as String?,
      masked: json['masked'] as bool? ?? false,
      maskReason: json['maskReason'] as String?,
      accessible: json['accessible'] as bool? ?? true,
    );
  }
}

/// 房间参与者
class RoomParticipant {
  final String orderId;
  final String userId;
  final String userName;
  final String? avatar;
  final RoomRole role;
  final int? seatIndex;
  final bool isMuted;
  final bool isSpeaking;
  final DateTime joinedAt;

  const RoomParticipant({
    required this.orderId,
    required this.userId,
    required this.userName,
    this.avatar,
    this.role = RoomRole.audience,
    this.seatIndex,
    this.isMuted = true,
    this.isSpeaking = false,
    required this.joinedAt,
  });

  bool get isOwner => role == RoomRole.owner;
  bool get isSpeaker => role == RoomRole.speaker;
  bool get isAudience => role == RoomRole.audience;
  bool get isOnSeat => seatIndex != null;

  RoomParticipant copyWith({
    String? orderId,
    String? userId,
    String? userName,
    String? avatar,
    RoomRole? role,
    int? seatIndex,
    bool? isMuted,
    bool? isSpeaking,
    DateTime? joinedAt,
  }) {
    return RoomParticipant(
      orderId: orderId ?? this.orderId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      avatar: avatar ?? this.avatar,
      role: role ?? this.role,
      seatIndex: seatIndex ?? this.seatIndex,
      isMuted: isMuted ?? this.isMuted,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'userId': userId,
    'userName': userName,
    'avatar': avatar,
    'role': role.name,
    'seatIndex': seatIndex,
    'isMuted': isMuted,
    'isSpeaking': isSpeaking,
    'joinedAt': joinedAt.toIso8601String(),
  };

  factory RoomParticipant.fromJson(Map<String, dynamic> json) {
    return RoomParticipant(
      orderId: json['orderId'] as String? ?? json['userId'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      avatar: json['avatar'] as String?,
      role: RoomRole.values.firstWhere(
        (e) => e.name == json['role'],
        orElse: () => RoomRole.audience,
      ),
      seatIndex: json['seatIndex'] as int?,
      isMuted: json['isMuted'] as bool? ?? true,
      isSpeaking: json['isSpeaking'] as bool? ?? false,
      joinedAt: DateTime.parse(json['joinedAt'] as String),
    );
  }
}

/// 创建房间请求
class CreateRoomRequest {
  final String name;
  final String? tag;
  final RoomAccess access;
  final String? password;
  final int maxSpeakers;
  final String? circleId;           // 关联的私密圈 ID
  final String? visibilityLevel;    // 可见性级别

  const CreateRoomRequest({
    required this.name,
    this.tag,
    this.access = RoomAccess.public,
    this.password,
    this.maxSpeakers = 8,
    this.circleId,
    this.visibilityLevel,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'tag': tag,
    'access': access.name,
    'password': password,
    'maxSpeakers': maxSpeakers,
    'circleId': circleId,
    'visibilityLevel': visibilityLevel ?? access.visibilityLevel,
  };
}
