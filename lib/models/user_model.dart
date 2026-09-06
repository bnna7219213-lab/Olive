import 'region_model.dart';

/// 用户模型
class User {
  final String id;
  final String name;
  final String? email;
  final String? avatar;
  final String? phone;
  final int coins; // 金币余额
  final int followers; // 粉丝数
  final int following; // 关注数
  final bool isVerified; // 是否认证
  final DateTime createdAt;
  final String? gender; // 性别: MALE / FEMALE / OTHER / PREFER_NOT_TO_SAY
  final RegionPath? region; // 注册地区（注册后不可更改）

  const User({
    required this.id,
    required this.name,
    this.email,
    this.avatar,
    this.phone,
    this.coins = 0,
    this.followers = 0,
    this.following = 0,
    this.isVerified = false,
    required this.createdAt,
    this.gender,
    this.region,
  });

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? avatar,
    String? phone,
    int? coins,
    int? followers,
    int? following,
    bool? isVerified,
    DateTime? createdAt,
    String? gender,
    RegionPath? region,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      avatar: avatar ?? this.avatar,
      phone: phone ?? this.phone,
      coins: coins ?? this.coins,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      isVerified: isVerified ?? this.isVerified,
      createdAt: createdAt ?? this.createdAt,
      gender: gender ?? this.gender,
      region: region ?? this.region,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar': avatar,
    'phone': phone,
    'coins': coins,
    'followers': followers,
    'following': following,
    'isVerified': isVerified,
    'createdAt': createdAt.toIso8601String(),
    'gender': gender,
    'region': region?.toJson(),
  };

  factory User.fromJson(Map<String, dynamic> json) {
    RegionPath? region;
    if (json['region'] is Map) {
      region = RegionPath.fromJson(json['region'] as Map<String, dynamic>);
    } else if (json['region'] is String) {
      region = RegionPath.fromPath(json['region'] as String);
    }

    return User(
      id: json['id']?.toString() ?? '',
      name: json['username']?.toString() ?? json['nickname']?.toString() ?? 'Unknown',
      email: json['email'] as String?,
      avatar: json['avatar'] as String?,
      phone: json['phone'] as String?,
      coins: json['coins'] as int? ?? 0,
      followers: json['followers'] as int? ?? 0,
      following: json['following'] as int? ?? 0,
      isVerified: json['isVerified'] as bool? ?? false,
      createdAt: json['createTime'] != null
          ? DateTime.tryParse(json['createTime'].toString()) ?? DateTime.now()
          : DateTime.now(),
      gender: json['gender'] as String?,
      region: region,
    );
  }
}

/// 登录响应
class AuthResponse {
  final User user;
  final String accessToken;
  final String refreshToken;
  final int expiresIn; // 秒

  const AuthResponse({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
  });

  Map<String, dynamic> toJson() => {
    'user': user.toJson(),
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresIn': expiresIn,
  };

  /// 从后端 ApiResponse 包装结构中解析
  factory AuthResponse.fromApiResponse(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? json;
    final userData = data['user'] as Map<String, dynamic>? ?? data;
    return AuthResponse(
      user: User.fromJson(userData),
      accessToken: data['accessToken'] as String? ?? '',
      refreshToken: data['refreshToken'] as String? ?? '',
      expiresIn: data['expiresIn'] as int? ?? 3600,
    );
  }

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? json;
    final userData = data['user'] as Map<String, dynamic>? ?? data;
    return AuthResponse(
      user: User.fromJson(userData),
      accessToken: data['accessToken'] as String? ?? json['accessToken'] as String? ?? '',
      refreshToken: data['refreshToken'] as String? ?? json['refreshToken'] as String? ?? '',
      expiresIn: data['expiresIn'] as int? ?? json['expiresIn'] as int? ?? 3600,
    );
  }
}

/// 登录请求
class LoginRequest {
  final String account; // 用户名或邮箱
  final String password;

  const LoginRequest({
    required this.account,
    required this.password,
  });

  Map<String, dynamic> toJson() => {
    'account': account,
    'password': password,
  };
}

/// 注册请求（性别+地区必填）
class RegisterRequest {
  final String username;   // 用户名
  final String email;      // 邮箱
  final String password;   // 密码
  final String? nickname;  // 昵称（可选）
  final String gender;     // 性别（必填）: MALE / FEMALE / OTHER / PREFER_NOT_TO_SAY
  final RegionPath? region; // 地区（注册必填，后续不可更改）

  const RegisterRequest({
    required this.username,
    required this.email,
    required this.password,
    this.nickname,
    required this.gender,
    this.region,
  });

  Map<String, dynamic> toJson() => {
    'username': username,
    'email': email,
    'password': password,
    'nickname': nickname,
    'gender': gender,
    'region': region?.toJson(),
  };
}
