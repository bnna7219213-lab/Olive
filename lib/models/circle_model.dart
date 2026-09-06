/// 圈层数据模型 - 对应后端 Circle 实体和 DTO
import 'package:flutter/material.dart';

/// 圈类型（与后端 Circle.CircleType 一致）
enum CircleType {
  /// 私密圈：第一级拦截，圈外完全不可见
  private,
  /// 半公开圈：第二级拦截，圈外可感知但内容遮罩
  semi,
  /// 公开圈：无圈层限制
  public;

  String get label {
    switch (this) {
      case CircleType.private:
        return '私密圈';
      case CircleType.semi:
        return '半公开圈';
      case CircleType.public:
        return '公开圈';
    }
  }

  String get description {
    switch (this) {
      case CircleType.private:
        return '邀请制，严格管控';
      case CircleType.semi:
        return '可发现但内容需加入后查看';
      case CircleType.public:
        return '公开开放，自由加入';
    }
  }

  IconData get icon {
    switch (this) {
      case CircleType.private:
        return Icons.lock;
      case CircleType.semi:
        return Icons.visibility;
      case CircleType.public:
        return Icons.groups;
    }
  }
}

/// 邀请模式（与后端 Circle.InviteMode 一致）
enum InviteMode {
  /// 仅邀请：只有被邀请才能加入
  inviteOnly,
  /// 申请制：用户可申请，圈主/管理员审批
  apply,
  /// 开放：任何人可直接加入
  open;

  String get label {
    switch (this) {
      case InviteMode.inviteOnly:
        return '仅受邀';
      case InviteMode.apply:
        return '申请审批';
      case InviteMode.open:
        return '开放加入';
    }
  }

  String get description {
    switch (this) {
      case InviteMode.inviteOnly:
        return '仅接受管理员邀请';
      case InviteMode.apply:
        return '申请后需管理员审批';
      case InviteMode.open:
        return '任何人可直接加入';
    }
  }
}

/// 成员角色（与后端 CircleMember.memberRole 一致）
enum MemberRole {
  /// 圈主 - 拥有全部权限
  owner,
  /// 管理员 - 可管理成员和内容
  admin,
  /// 普通成员
  member;

  String get label {
    switch (this) {
      case MemberRole.owner:
        return '圈主';
      case MemberRole.admin:
        return '管理员';
      case MemberRole.member:
        return '成员';
    }
  }

  Color get color {
    switch (this) {
      case MemberRole.owner:
        return Colors.amber;
      case MemberRole.admin:
        return Colors.deepPurple;
      case MemberRole.member:
        return Colors.grey;
    }
  }
}

/// 申请状态
enum ApplicationStatus {
  /// 待审核
  pending,
  /// 已通过
  approved,
  /// 已拒绝
  rejected,
  /// 已取消
  cancelled;

  String get label {
    switch (this) {
      case ApplicationStatus.pending:
        return '待审核';
      case ApplicationStatus.approved:
        return '已通过';
      case ApplicationStatus.rejected:
        return '已拒绝';
      case ApplicationStatus.cancelled:
        return '已取消';
    }
  }

  Color get color {
    switch (this) {
      case ApplicationStatus.pending:
        return Colors.orange;
      case ApplicationStatus.approved:
        return Colors.green;
      case ApplicationStatus.rejected:
        return Colors.red;
      case ApplicationStatus.cancelled:
        return Colors.grey;
    }
  }
}

/// 圈数据模型
class Circle {
  final String circleId;
  final String name;
  final String? description;
  final String circleType;
  final String inviteMode;
  final int maxMembers;
  final int memberCount;
  final String? avatar;
  final List<String> tags;
  final int? ownerId;
  final String ownerName;
  final String? memberRole;
  final bool isMember;
  final bool isActive;
  final int? userTier;          // 当前用户在圈中的层等级
  final int currentInfoTier;    // 圈当前信息保密层级
  final DateTime createTime;
  final DateTime? updateTime;

  const Circle({
    required this.circleId,
    required this.name,
    this.description,
    required this.circleType,
    required this.inviteMode,
    this.maxMembers = 500,
    this.memberCount = 0,
    this.avatar,
    this.tags = const [],
    this.ownerId,
    this.ownerName = '',
    this.memberRole,
    this.isMember = false,
    this.isActive = true,
    this.userTier,
    this.currentInfoTier = 1,
    required this.createTime,
    this.updateTime,
  });

  /// 兼容旧字段名的 getter
  String get id => circleId;
  String? get currentUserRole => memberRole;
  bool get isJoined => isMember;
  DateTime get createdAt => createTime;
  DateTime? get updatedAt => updateTime;

  CircleType get type => CircleType.values.firstWhere(
        (e) => e.name == circleType.toLowerCase(),
        orElse: () => CircleType.private,
      );

  InviteMode get mode => InviteMode.values.firstWhere(
        (e) => e.name == _parseInviteMode(inviteMode),
        orElse: () => InviteMode.open,
      );

  MemberRole? get role {
    if (memberRole == null) return null;
    return MemberRole.values.firstWhere(
      (e) => e.name == memberRole!.toLowerCase(),
      orElse: () => MemberRole.member,
    );
  }

  bool get isOwner => memberRole == 'OWNER';
  bool get isAdmin => memberRole == 'OWNER' || memberRole == 'ADMIN';
  bool get isFull => memberCount >= maxMembers;

  static String _parseInviteMode(String mode) {
    switch (mode) {
      case 'INVITE_ONLY': return 'inviteOnly';
      case 'APPLY': return 'apply';
      case 'OPEN': return 'open';
      default: return mode.toLowerCase();
    }
  }

  factory Circle.fromJson(Map<String, dynamic> json) {
    return Circle(
      circleId: json['circleId'] as String? ?? json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      circleType: json['circleType'] as String? ?? 'PRIVATE',
      inviteMode: json['inviteMode'] as String? ?? 'INVITE_ONLY',
      maxMembers: json['maxMembers'] as int? ?? 500,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      avatar: json['avatar'] as String?,
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
      ownerId: (json['ownerId'] as num?)?.toInt(),
      ownerName: json['ownerName'] as String? ?? '',
      memberRole: json['memberRole'] as String?,
      isMember: json['isMember'] as bool? ?? false,
      isActive: json['isActive'] as bool? ?? true,
      userTier: (json['userTier'] as num?)?.toInt(),
      currentInfoTier: (json['currentInfoTier'] as num?)?.toInt() ?? 1,
      createTime: DateTime.tryParse(json['createTime'] as String? ?? '') ?? DateTime.now(),
      updateTime: json['updateTime'] != null ? DateTime.tryParse(json['updateTime'] as String) : null,
    );
  }

  Circle copyWith({
    String? circleId,
    String? name,
    String? description,
    String? circleType,
    String? inviteMode,
    int? maxMembers,
    int? memberCount,
    String? avatar,
    List<String>? tags,
    int? ownerId,
    String? ownerName,
    String? memberRole,
    bool? isMember,
    bool? isActive,
    int? userTier,
    int? currentInfoTier,
    DateTime? createTime,
    DateTime? updateTime,
  }) {
    return Circle(
      circleId: circleId ?? this.circleId,
      name: name ?? this.name,
      description: description ?? this.description,
      circleType: circleType ?? this.circleType,
      inviteMode: inviteMode ?? this.inviteMode,
      maxMembers: maxMembers ?? this.maxMembers,
      memberCount: memberCount ?? this.memberCount,
      avatar: avatar ?? this.avatar,
      tags: tags ?? this.tags,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      memberRole: memberRole ?? this.memberRole,
      isMember: isMember ?? this.isMember,
      isActive: isActive ?? this.isActive,
      userTier: userTier ?? this.userTier,
      currentInfoTier: currentInfoTier ?? this.currentInfoTier,
      createTime: createTime ?? this.createTime,
      updateTime: updateTime ?? this.updateTime,
    );
  }
}

/// 圈成员（与后端 CircleMemberResponse 一致）
class CircleMember {
  final int userId;
  final String username;
  final String? nickname;
  final String? avatar;
  final String memberRole;
  final int tier;            // 圈层等级
  final DateTime joinTime;

  const CircleMember({
    required this.userId,
    required this.username,
    this.nickname,
    this.avatar,
    this.memberRole = 'MEMBER',
    this.tier = 1,
    required this.joinTime,
  });

  String get role => memberRole;
  DateTime get joinedAt => joinTime;

  MemberRole get memberRoleEnum => MemberRole.values.firstWhere(
        (e) => e.name == memberRole.toLowerCase(),
        orElse: () => MemberRole.member,
      );

  String get displayName => nickname ?? username;

  factory CircleMember.fromJson(Map<String, dynamic> json) {
    return CircleMember(
      userId: (json['userId'] as num?)?.toInt() ?? 0,
      username: json['username'] as String? ?? '',
      nickname: json['nickname'] as String?,
      avatar: json['avatar'] as String?,
      memberRole: json['memberRole'] as String? ?? 'MEMBER',
      tier: (json['tier'] as num?)?.toInt() ?? 1,
      joinTime: DateTime.tryParse(json['joinTime'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// 圈申请（与后端 CircleApplicationResponse 一致）
class CircleApplication {
  final String applicationId;
  final String circleId;
  final String circleName;
  final int applicantId;
  final String? applicantNickname;
  final String? applicantAvatar;
  final String status;
  final String? message;
  final DateTime createTime;

  const CircleApplication({
    required this.applicationId,
    required this.circleId,
    required this.circleName,
    required this.applicantId,
    this.applicantNickname,
    this.applicantAvatar,
    required this.status,
    this.message,
    required this.createTime,
  });

  /// 兼容旧字段名
  String get id => applicationId;
  String get userId => applicantId.toString();
  String get username => applicantNickname ?? '';
  String? get nickname => applicantNickname;
  String? get avatar => applicantAvatar;
  DateTime get createdAt => createTime;

  ApplicationStatus get appStatus => ApplicationStatus.values.firstWhere(
        (e) => e.name == status.toLowerCase(),
        orElse: () => ApplicationStatus.pending,
      );

  factory CircleApplication.fromJson(Map<String, dynamic> json) {
    return CircleApplication(
      applicationId: json['applicationId'] as String? ?? json['id']?.toString() ?? '',
      circleId: json['circleId'] as String? ?? '',
      circleName: json['circleName'] as String? ?? '',
      applicantId: (json['applicantId'] as num?)?.toInt() ?? 0,
      applicantNickname: json['applicantNickname'] as String?,
      applicantAvatar: json['applicantAvatar'] as String?,
      status: json['status'] as String? ?? 'PENDING',
      message: json['message'] as String?,
      createTime: DateTime.tryParse(json['createTime'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// 创建圈请求
class CreateCircleRequest {
  final String name;
  final String? description;
  final String circleType;
  final String inviteMode;
  final int? maxMembers;
  final String? avatar;
  final List<String> tags;

  const CreateCircleRequest({
    required this.name,
    this.description,
    this.circleType = 'PRIVATE',
    this.inviteMode = 'INVITE_ONLY',
    this.maxMembers,
    this.avatar,
    this.tags = const [],
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        if (description != null) 'description': description,
        'circleType': circleType,
        'inviteMode': inviteMode,
        if (maxMembers != null) 'maxMembers': maxMembers,
        if (avatar != null) 'avatar': avatar,
        if (tags.isNotEmpty) 'tags': tags,
      };
}

/// 更新圈请求
class UpdateCircleRequest {
  final String? name;
  final String? description;
  final String? circleType;
  final String? inviteMode;
  final int? maxMembers;
  final String? avatar;
  final List<String>? tags;
  final int? currentInfoTier;

  const UpdateCircleRequest({
    this.name,
    this.description,
    this.circleType,
    this.inviteMode,
    this.maxMembers,
    this.avatar,
    this.tags,
    this.currentInfoTier,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name;
    if (description != null) map['description'] = description;
    if (circleType != null) map['circleType'] = circleType;
    if (inviteMode != null) map['inviteMode'] = inviteMode;
    if (maxMembers != null) map['maxMembers'] = maxMembers;
    if (avatar != null) map['avatar'] = avatar;
    if (tags != null) map['tags'] = tags;
    if (currentInfoTier != null) map['currentInfoTier'] = currentInfoTier;
    return map;
  }
}

/// 邀请成员请求
class InviteMemberRequest {
  final String userId;
  final String? role;

  const InviteMemberRequest({required this.userId, this.role});

  Map<String, dynamic> toJson() => {
        'userId': userId,
        if (role != null) 'role': role,
      };
}
