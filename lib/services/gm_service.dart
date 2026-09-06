/// GM (Game Master) 服务
/// 提供房间管理功能：踢人、禁言、限制用户等

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../core/auth_storage.dart';

/// GM权限类型
enum GMPermission {
  kick,       // 踢人
  mute,       // 禁言
  banGift,    // 禁止送礼
  banMic,     // 禁止上麦
  banEnter,   // 禁止进入
  manageGM,   // 管理其他GM
}

/// 限制类型
enum RestrictionType {
  mute,       // 禁言
  banGift,    // 禁止送礼
  banMic,     // 禁止上麦
  banEnter,   // 禁止进入
  kick,       // 踢出房间
}

/// 用户限制记录
class UserRestriction {
  final int id;
  final int userId;
  final String userNickname;
  final String? userAvatar;
  final int restrictedBy;
  final String restrictedByNickname;
  final RestrictionType type;
  final String? reason;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isActive;

  UserRestriction({
    required this.id,
    required this.userId,
    required this.userNickname,
    this.userAvatar,
    required this.restrictedBy,
    required this.restrictedByNickname,
    required this.type,
    this.reason,
    required this.createdAt,
    this.expiresAt,
    required this.isActive,
  });

  factory UserRestriction.fromJson(Map<String, dynamic> json) {
    return UserRestriction(
      id: json['id'] ?? 0,
      userId: json['userId'] ?? 0,
      userNickname: json['userNickname'] ?? '',
      userAvatar: json['userAvatar'],
      restrictedBy: json['restrictedBy'] ?? 0,
      restrictedByNickname: json['restrictedByNickname'] ?? '',
      type: RestrictionType.values.firstWhere(
        (e) => e.name == (json['type'] ?? '').toString().toUpperCase(),
        orElse: () => RestrictionType.mute,
      ),
      reason: json['reason'],
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      expiresAt: json['expiresAt'] != null ? DateTime.tryParse(json['expiresAt']) : null,
      isActive: json['isActive'] ?? true,
    );
  }

  /// 是否已过期
  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  /// 剩余时间
  Duration? get remainingTime {
    if (expiresAt == null) return null;
    final diff = expiresAt!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}

/// GM 信息
class GMInfo {
  final int userId;
  final String nickname;
  final String? avatar;
  final String gmType; // SYSTEM, ANCHOR, APPOINTED
  final List<String> permissions;
  final DateTime appointedAt;

  GMInfo({
    required this.userId,
    required this.nickname,
    this.avatar,
    required this.gmType,
    required this.permissions,
    required this.appointedAt,
  });

  factory GMInfo.fromJson(Map<String, dynamic> json) {
    return GMInfo(
      userId: json['userId'] ?? 0,
      nickname: json['nickname'] ?? '',
      avatar: json['avatar'],
      gmType: json['gmType'] ?? 'APPOINTED',
      permissions: List<String>.from(json['permissions'] ?? []),
      appointedAt: DateTime.tryParse(json['appointedAt'] ?? '') ?? DateTime.now(),
    );
  }

  bool get isSystemGM => gmType == 'SYSTEM';
  bool get isAnchorGM => gmType == 'ANCHOR';
  bool get isAppointedGM => gmType == 'APPOINTED';
}

/// 房间成员（GM视角）
class RoomMember {
  final int id;
  final int userId;
  final String nickname;
  final String? avatar;
  final bool isInvisible; // 是否隐身（GM可见）
  final bool isOnline;
  final bool isMuted;
  final bool isGiftBanned;
  final bool isMicBanned;
  final bool isEnterBanned;
  final DateTime? muteExpiresAt;
  final DateTime? giftBanExpiresAt;
  final DateTime? micBanExpiresAt;
  final DateTime? enterBanExpiresAt;
  final DateTime joinedAt;

  RoomMember({
    required this.id,
    required this.userId,
    required this.nickname,
    this.avatar,
    required this.isInvisible,
    required this.isOnline,
    required this.isMuted,
    required this.isGiftBanned,
    required this.isMicBanned,
    required this.isEnterBanned,
    this.muteExpiresAt,
    this.giftBanExpiresAt,
    this.micBanExpiresAt,
    this.enterBanExpiresAt,
    required this.joinedAt,
  });

  factory RoomMember.fromJson(Map<String, dynamic> json) {
    return RoomMember(
      id: json['id'] ?? 0,
      userId: json['userId'] ?? 0,
      nickname: json['nickname'] ?? '',
      avatar: json['avatar'],
      isInvisible: json['isInvisible'] ?? false,
      isOnline: json['isOnline'] ?? false,
      isMuted: json['isMuted'] ?? false,
      isGiftBanned: json['isGiftBanned'] ?? false,
      isMicBanned: json['isMicBanned'] ?? false,
      isEnterBanned: json['isEnterBanned'] ?? false,
      muteExpiresAt: json['muteExpiresAt'] != null ? DateTime.tryParse(json['muteExpiresAt']) : null,
      giftBanExpiresAt: json['giftBanExpiresAt'] != null ? DateTime.tryParse(json['giftBanExpiresAt']) : null,
      micBanExpiresAt: json['micBanExpiresAt'] != null ? DateTime.tryParse(json['micBanExpiresAt']) : null,
      enterBanExpiresAt: json['enterBanExpiresAt'] != null ? DateTime.tryParse(json['enterBanExpiresAt']) : null,
      joinedAt: DateTime.tryParse(json['joinedAt'] ?? '') ?? DateTime.now(),
    );
  }

  /// 获取活跃的限制信息
  String get activeRestrictions {
    List<String> restrictions = [];
    if (isMuted) restrictions.add('禁言中');
    if (isGiftBanned) restrictions.add('禁止送礼');
    if (isMicBanned) restrictions.add('禁止上麦');
    if (isEnterBanned) restrictions.add('禁止进入');
    return restrictions.isEmpty ? '正常' : restrictions.join('、');
  }
}

/// 限制操作请求
class RestrictUserRequest {
  final int targetUserId;
  final RestrictionType type;
  final String? reason;
  final int? durationMinutes; // null表示永久

  RestrictUserRequest({
    required this.targetUserId,
    required this.type,
    this.reason,
    this.durationMinutes,
  });

  Map<String, dynamic> toJson() {
    return {
      'targetUserId': targetUserId,
      'restrictionType': type.name.toUpperCase(),
      'reason': reason,
      'durationMinutes': durationMinutes,
    };
  }
}

class GMService {
  final String baseUrl = ApiConfig.baseUrl;
  final AuthStorage _authStorage = AuthStorage();

  /// 获取当前用户在房间的GM身份
  Future<GMInfo?> checkGMStatus(String roomId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/gm/check/$roomId'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return GMInfo.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('GMService.checkGMStatus error: $e');
      return null;
    }
  }

  /// 获取房间所有成员（GM可见完整列表）
  Future<List<RoomMember>> getRoomMembers(String roomId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return [];

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/gm/$roomId/members'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((e) => RoomMember.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('GMService.getRoomMembers error: $e');
      return [];
    }
  }

  /// 获取房间限制记录
  Future<List<UserRestriction>> getRestrictions(String roomId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return [];

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/gm/$roomId/restrictions'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((e) => UserRestriction.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('GMService.getRestrictions error: $e');
      return [];
    }
  }

  /// 踢人
  Future<bool> kickUser(String roomId, int userId, {String? reason}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/gm/$roomId/kick/$userId'),
        headers: ApiConfig.headers(token),
        body: json.encode({'reason': reason ?? '违反社区规定'}),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('GMService.kickUser error: $e');
      return false;
    }
  }

  /// 禁言/限制用户
  Future<bool> restrictUser(String roomId, RestrictUserRequest request) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/gm/$roomId/restrict'),
        headers: ApiConfig.headers(token),
        body: json.encode(request.toJson()),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('GMService.restrictUser error: $e');
      return false;
    }
  }

  /// 解除限制
  Future<bool> removeRestriction(String roomId, int restrictionId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/gm/$roomId/restrictions/$restrictionId'),
        headers: ApiConfig.headers(token),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('GMService.removeRestriction error: $e');
      return false;
    }
  }

  /// 任命新GM
  Future<bool> appointGM(String roomId, int userId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/gm/$roomId/appoint'),
        headers: ApiConfig.headers(token),
        body: json.encode({'userId': userId}),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('GMService.appointGM error: $e');
      return false;
    }
  }

  /// 撤销GM
  Future<bool> revokeGM(String roomId, int gmUserId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/gm/$roomId/gms/$gmUserId'),
        headers: ApiConfig.headers(token),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('GMService.revokeGM error: $e');
      return false;
    }
  }

  /// 获取房间所有GM列表
  Future<List<GMInfo>> getRoomGMs(String roomId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return [];

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/gm/$roomId/gms'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((e) => GMInfo.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('GMService.getRoomGMs error: $e');
      return [];
    }
  }
}
