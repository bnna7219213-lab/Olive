/// 用户服务 - 处理用户资料相关功能
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../core/auth_storage.dart';

/// 用户资料模型
class UserProfile {
  final int id;
  final String username;
  final String nickname;
  final String email;
  final String? avatar;
  final String? bio;
  final String? gender;
  final String? birthday;
  final String? location;
  final int coinBalance;
  final int followingCount;
  final int followerCount;
  final int postCount;
  final String role;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
  final bool isFollowed;

  UserProfile({
    required this.id,
    required this.username,
    required this.nickname,
    required this.email,
    this.avatar,
    this.bio,
    this.gender,
    this.birthday,
    this.location,
    this.coinBalance = 0,
    this.followingCount = 0,
    this.followerCount = 0,
    this.postCount = 0,
    this.role = 'USER',
    this.createdAt,
    this.lastLoginAt,
    this.isFollowed = false,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] ?? 0,
      username: json['username'] ?? '',
      nickname: json['nickname'] ?? '',
      email: json['email'] ?? '',
      avatar: json['avatar'],
      bio: json['bio'],
      gender: json['gender'],
      birthday: json['birthday'],
      location: json['location'],
      coinBalance: json['coinBalance'] ?? 0,
      followingCount: json['followingCount'] ?? 0,
      followerCount: json['followerCount'] ?? 0,
      postCount: json['postCount'] ?? 0,
      role: json['role'] ?? 'USER',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) : null,
      lastLoginAt: json['lastLoginAt'] != null ? DateTime.tryParse(json['lastLoginAt']) : null,
      isFollowed: json['isFollowed'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'nickname': nickname,
      'email': email,
      'avatar': avatar,
      'bio': bio,
      'gender': gender,
      'birthday': birthday,
      'location': location,
      'coinBalance': coinBalance,
      'followingCount': followingCount,
      'followerCount': followerCount,
      'postCount': postCount,
      'role': role,
    };
  }

  UserProfile copyWith({
    int? id,
    String? username,
    String? nickname,
    String? email,
    String? avatar,
    String? bio,
    String? gender,
    String? birthday,
    String? location,
    int? coinBalance,
    int? followingCount,
    int? followerCount,
    int? postCount,
    String? role,
    DateTime? createdAt,
    DateTime? lastLoginAt,
    bool? isFollowed,
  }) {
    return UserProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      nickname: nickname ?? this.nickname,
      email: email ?? this.email,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      gender: gender ?? this.gender,
      birthday: birthday ?? this.birthday,
      location: location ?? this.location,
      coinBalance: coinBalance ?? this.coinBalance,
      followingCount: followingCount ?? this.followingCount,
      followerCount: followerCount ?? this.followerCount,
      postCount: postCount ?? this.postCount,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      isFollowed: isFollowed ?? this.isFollowed,
    );
  }

  String get genderLabel {
    switch (gender) {
      case 'male':
        return '男';
      case 'female':
        return '女';
      default:
        return '保密';
    }
  }
}

/// 金币记录模型
class CoinHistory {
  final int id;
  final int amount;
  final String type; // EARN, SPEND, RECHARGE, WITHDRAW
  final String? reason;
  final int balanceBefore;
  final int balanceAfter;
  final String? relatedId;
  final DateTime createdAt;

  CoinHistory({
    required this.id,
    required this.amount,
    required this.type,
    this.reason,
    required this.balanceBefore,
    required this.balanceAfter,
    this.relatedId,
    required this.createdAt,
  });

  factory CoinHistory.fromJson(Map<String, dynamic> json) {
    return CoinHistory(
      id: json['id'] ?? 0,
      amount: json['amount'] ?? 0,
      type: json['type'] ?? '',
      reason: json['reason'],
      balanceBefore: json['balanceBefore'] ?? 0,
      balanceAfter: json['balanceAfter'] ?? 0,
      relatedId: json['relatedId'],
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }

  String get typeLabel {
    switch (type) {
      case 'EARN':
        return '获得';
      case 'SPEND':
        return '消费';
      case 'RECHARGE':
        return '充值';
      case 'WITHDRAW':
        return '提现';
      default:
        return type;
    }
  }

  bool get isPositive => type == 'EARN' || type == 'RECHARGE';
}

class UserService {
  final String baseUrl = ApiConfig.baseUrl;
  final AuthStorage _authStorage = AuthStorage();

  /// 获取当前用户资料
  Future<UserProfile?> getCurrentProfile() async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/me'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return UserProfile.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('UserService.getCurrentProfile error: $e');
      return null;
    }
  }

  /// 获取指定用户资料
  Future<UserProfile?> getUserProfile(int userId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/$userId'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return UserProfile.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('UserService.getUserProfile error: $e');
      return null;
    }
  }

  /// 更新个人资料
  Future<UserProfile?> updateProfile({
    String? nickname,
    String? bio,
    String? gender,
    String? birthday,
    String? location,
  }) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final body = <String, dynamic>{};
      if (nickname != null) body['nickname'] = nickname;
      if (bio != null) body['bio'] = bio;
      if (gender != null) body['gender'] = gender;
      if (birthday != null) body['birthday'] = birthday;
      if (location != null) body['location'] = location;

      final response = await http.put(
        Uri.parse('$baseUrl/api/users/profile'),
        headers: ApiConfig.headers(token),
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return UserProfile.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('UserService.updateProfile error: $e');
      return null;
    }
  }

  /// 上传头像
  Future<String?> uploadAvatar(String filePath) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/users/avatar'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return data['data'];
        }
      }
      return null;
    } catch (e) {
      print('UserService.uploadAvatar error: $e');
      return null;
    }
  }

  /// 修改密码
  Future<bool> changePassword(String oldPassword, String newPassword) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/users/password'),
        headers: ApiConfig.headers(token),
        body: json.encode({
          'oldPassword': oldPassword,
          'newPassword': newPassword,
        }),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('UserService.changePassword error: $e');
      return false;
    }
  }

  /// 获取金币记录
  Future<List<CoinHistory>> getCoinHistory({int page = 0, int size = 20}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return [];

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/coin-history?page=$page&size=$size'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((e) => CoinHistory.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('UserService.getCoinHistory error: $e');
      return [];
    }
  }
}
