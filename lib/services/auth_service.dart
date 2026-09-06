import 'dart:async';
import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../config/server_config.dart';
import '../models/user_model.dart';

/// 认证服务 - 处理登录、注册、JWT Token 管理
class AuthService {
  final Dio _dio;
  static const String _tokenBoxName = 'auth_tokens';
  static const String _userBoxName = 'user_info';

  Box<String>? _tokenBox;
  Box<String>? _userBox;

  User? _currentUser;
  String? _accessToken;
  String? _refreshToken;
  Timer? _tokenRefreshTimer;

  User? get currentUser => _currentUser;
  String? get accessToken => _accessToken;
  bool get isLoggedIn => _accessToken != null && _currentUser != null;

  AuthService({Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options.baseUrl = ServerConfig.apiBaseUrl;
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 10);
  }

  /// 初始化 - 加载本地存储的Token
  Future<void> init() async {
    _tokenBox = await Hive.openBox<String>(_tokenBoxName);
    _userBox = await Hive.openBox<String>(_userBoxName);

    _accessToken = _tokenBox?.get('accessToken');
    _refreshToken = _tokenBox?.get('refreshToken');

    final userJson = _userBox?.get('user');
    if (userJson != null) {
      try {
        _currentUser = User.fromJson(Map<String, dynamic>.from(
          Uri.splitQueryString(userJson).map((k, v) => MapEntry(k, v)),
        ));
      } catch (_) {
        // 解析失败，清除用户数据
        _currentUser = null;
      }
    }

    // 如果有Token，设置自动刷新
    if (_accessToken != null) {
      _dio.options.headers['Authorization'] = 'Bearer $_accessToken';
    }
  }

  /// 登录
  Future<AuthResponse> login(LoginRequest request) async {
    try {
      final response = await _dio.post('/auth/login', data: request.toJson());

      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(response.data);
        await _saveAuthData(authResponse);
        return authResponse;
      }

      throw Exception('登录失败');
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// 注册
  Future<AuthResponse> register(RegisterRequest request) async {
    try {
      final response = await _dio.post('/auth/register', data: request.toJson());

      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(response.data);
        await _saveAuthData(authResponse);
        return authResponse;
      }

      throw Exception('注册失败');
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// 刷新Token
  Future<bool> refreshToken() async {
    if (_refreshToken == null) return false;

    try {
      final response = await _dio.post(
        '/auth/refresh',
        data: {'refreshToken': _refreshToken},
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['accessToken'] as String;
        final newRefreshToken = response.data['refreshToken'] as String?;

        await _tokenBox?.put('accessToken', newAccessToken);
        if (newRefreshToken != null) {
          await _tokenBox?.put('refreshToken', newRefreshToken);
        }

        _accessToken = newAccessToken;
        if (newRefreshToken != null) {
          _refreshToken = newRefreshToken;
        }

        _dio.options.headers['Authorization'] = 'Bearer $_accessToken';
        return true;
      }

      return false;
    } catch (_) {
      await logout();
      return false;
    }
  }

  /// 登出
  Future<void> logout() async {
    _tokenRefreshTimer?.cancel();
    _accessToken = null;
    _refreshToken = null;
    _currentUser = null;

    await _tokenBox?.clear();
    await _userBox?.clear();

    _dio.options.headers.remove('Authorization');
  }

  /// 更新用户信息
  Future<void> updateUser(User user) async {
    _currentUser = user;
    // 保存到本地
  }

  /// 保存认证数据
  Future<void> _saveAuthData(AuthResponse response) async {
    _currentUser = response.user;
    _accessToken = response.accessToken;
    _refreshToken = response.refreshToken;

    // 保存Token
    await _tokenBox?.put('accessToken', response.accessToken);
    await _tokenBox?.put('refreshToken', response.refreshToken);

    // 保存用户信息
    final userJson = response.user.toJson().entries
        .map((e) => '${e.key}=${e.value}')
        .join('&');
    await _userBox?.put('user', userJson);

    // 设置全局Header
    _dio.options.headers['Authorization'] = 'Bearer ${response.accessToken}';

    // 设置Token自动刷新
    _scheduleTokenRefresh(response.expiresIn);
  }

  /// 定时刷新Token (提前5分钟刷新)
  void _scheduleTokenRefresh(int expiresIn) {
    _tokenRefreshTimer?.cancel();

    // 提前5分钟刷新
    final refreshIn = (expiresIn - 300) * 1000;
    if (refreshIn > 0) {
      _tokenRefreshTimer = Timer(Duration(milliseconds: refreshIn), () {
        refreshToken();
      });
    }
  }

  /// 处理Dio错误
  Exception _handleDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return Exception('网络连接超时');
      case DioExceptionType.connectionError:
        return Exception('网络连接失败，请检查网络');
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final message = e.response?.data?['message'] ?? e.response?.data?['msg'];
        switch (statusCode) {
          case 400:
            return Exception(message ?? '请求参数错误');
          case 401:
            return Exception('登录已过期，请重新登录');
          case 403:
            return Exception('没有权限');
          case 404:
            return Exception('资源不存在');
          case 500:
            return Exception('服务器错误');
          default:
            return Exception(message ?? '请求失败');
        }
      default:
        return Exception('网络错误');
    }
  }

  /// 释放资源
  void dispose() {
    _tokenRefreshTimer?.cancel();
  }
}
