import 'package:hive_flutter/hive_flutter.dart';

class AuthStorage {
  static const String _boxName = 'auth';
  static const String _tokenKey = 'token';
  static const String _userIdKey = 'userId';

  static Future<void> init() async {
    await Hive.openBox(_boxName);
  }

  static Future<void> saveToken(String token) async {
    final box = Hive.box(_boxName);
    await box.put(_tokenKey, token);
  }

  static String? getToken() {
    final box = Hive.box(_boxName);
    return box.get(_tokenKey);
  }

  /// 实例方法：获取访问令牌（与静态方法 getToken() 等价）
  Future<String?> getAccessToken() async {
    return getToken();
  }

  static Future<void> saveUserId(String userId) async {
    final box = Hive.box(_boxName);
    await box.put(_userIdKey, userId);
  }

  static String? getUserId() {
    final box = Hive.box(_boxName);
    return box.get(_userIdKey);
  }

  static Future<void> clear() async {
    final box = Hive.box(_boxName);
    await box.clear();
  }
}
