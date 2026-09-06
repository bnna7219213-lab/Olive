/// GM 限制操作类型
enum GmActionType {
  kick,      // 踢出房间
  muteChat,  // 禁言
  muteGift,  // 禁送礼
  muteMic,   // 禁麦
  banEnter,  // 禁入
}

/// GM 限制状态
class GmRestriction {
  final String id;
  final String userId;
  final String roomId;
  final GmActionType actionType;
  final DateTime startTime;
  final DateTime? endTime;
  final String? reason;
  final String? operatorId; // 操作者 GM 的 ID

  const GmRestriction({
    required this.id,
    required this.userId,
    required this.roomId,
    required this.actionType,
    required this.startTime,
    this.endTime,
    this.reason,
    this.operatorId,
  });

  bool get isActive {
    if (endTime == null) return true;
    return DateTime.now().isBefore(endTime!);
  }

  Duration? get remainingTime {
    if (endTime == null) return null;
    final remaining = endTime!.difference(DateTime.now());
    return remaining.isNegative ? null : remaining;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'roomId': roomId,
        'actionType': actionType.name,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'reason': reason,
        'operatorId': operatorId,
      };

  factory GmRestriction.fromJson(Map<String, dynamic> json) {
    return GmRestriction(
      id: json['id'] as String,
      userId: json['userId'] as String,
      roomId: json['roomId'] as String,
      actionType: GmActionType.values.firstWhere(
        (e) => e.name == json['actionType'],
        orElse: () => GmActionType.muteChat,
      ),
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      reason: json['reason'] as String?,
      operatorId: json['operatorId'] as String?,
    );
  }
}

/// GM 操作日志
class GmOperationLog {
  final String id;
  final String operatorId;
  final String operatorName;
  final String targetUserId;
  final String targetUserName;
  final GmActionType actionType;
  final String roomId;
  final String? reason;
  final DateTime createdAt;

  const GmOperationLog({
    required this.id,
    required this.operatorId,
    required this.operatorName,
    required this.targetUserId,
    required this.targetUserName,
    required this.actionType,
    required this.roomId,
    this.reason,
    required this.createdAt,
  });

  String get actionTypeName {
    switch (actionType) {
      case GmActionType.kick:
        return '踢出房间';
      case GmActionType.muteChat:
        return '禁言';
      case GmActionType.muteGift:
        return '禁送礼';
      case GmActionType.muteMic:
        return '禁麦';
      case GmActionType.banEnter:
        return '禁入';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'operatorId': operatorId,
        'operatorName': operatorName,
        'targetUserId': targetUserId,
        'targetUserName': targetUserName,
        'actionType': actionType.name,
        'roomId': roomId,
        'reason': reason,
        'createdAt': createdAt.toIso8601String(),
      };

  factory GmOperationLog.fromJson(Map<String, dynamic> json) {
    return GmOperationLog(
      id: json['id'] as String,
      operatorId: json['operatorId'] as String,
      operatorName: json['operatorName'] as String,
      targetUserId: json['targetUserId'] as String,
      targetUserName: json['targetUserName'] as String,
      actionType: GmActionType.values.firstWhere(
        (e) => e.name == json['actionType'],
        orElse: () => GmActionType.muteChat,
      ),
      roomId: json['roomId'] as String,
      reason: json['reason'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

/// 在线用户信息（用于 GM 面板）
class OnlineUserInfo {
  final String id;
  final String userId;
  final String userName;
  final String avatar;
  final String? roomId;
  final String? roomName;
  final bool isMuted;      // 是否被禁言
  final bool isGiftMuted;  // 是否被禁送礼
  final bool isMicBanned;   // 是否被禁麦
  final DateTime joinedAt;
  final bool isHost;       // 是否是房主
  final bool isCoHost;     // 是否是主持人

  const OnlineUserInfo({
    required this.id,
    required this.userId,
    required this.userName,
    required this.avatar,
    this.roomId,
    this.roomName,
    this.isMuted = false,
    this.isGiftMuted = false,
    this.isMicBanned = false,
    required this.joinedAt,
    this.isHost = false,
    this.isCoHost = false,
  });

  bool get isInRoom => roomId != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'avatar': avatar,
        'roomId': roomId,
        'roomName': roomName,
        'isMuted': isMuted,
        'isGiftMuted': isGiftMuted,
        'isMicBanned': isMicBanned,
        'joinedAt': joinedAt.toIso8601String(),
        'isHost': isHost,
        'isCoHost': isCoHost,
      };

  factory OnlineUserInfo.fromJson(Map<String, dynamic> json) {
    return OnlineUserInfo(
      id: json['id'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      avatar: json['avatar'] as String,
      roomId: json['roomId'] as String?,
      roomName: json['roomName'] as String?,
      isMuted: json['isMuted'] as bool? ?? false,
      isGiftMuted: json['isGiftMuted'] as bool? ?? false,
      isMicBanned: json['isMicBanned'] as bool? ?? false,
      joinedAt: DateTime.parse(json['joinedAt'] as String),
      isHost: json['isHost'] as bool? ?? false,
      isCoHost: json['isCoHost'] as bool? ?? false,
    );
  }
}
