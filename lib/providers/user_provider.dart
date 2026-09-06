/// 用户Provider - 管理用户状态
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/user_service.dart';

/// Riverpod Provider 实例
final userProvider = ChangeNotifierProvider<UserProvider>((ref) => UserProvider());

class UserProvider extends ChangeNotifier {
  final UserService _userService = UserService();

  UserProfile? _profile;
  List<CoinHistory> _coinHistory = [];
  bool _isLoading = false;
  bool _isUpdating = false;
  String? _errorMessage;

  // Getter
  UserProfile? get profile => _profile;
  List<CoinHistory> get coinHistory => _coinHistory;
  bool get isLoading => _isLoading;
  bool get isUpdating => _isUpdating;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _profile != null;

  /// 加载当前用户资料
  Future<void> loadProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _profile = await _userService.getCurrentProfile();
      if (_profile == null) {
        _errorMessage = '获取用户资料失败';
      }
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// 刷新用户资料
  Future<void> refreshProfile() async {
    await loadProfile();
  }

  /// 更新个人资料
  Future<bool> updateProfile({
    String? nickname,
    String? bio,
    String? gender,
    String? birthday,
    String? location,
  }) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _userService.updateProfile(
        nickname: nickname,
        bio: bio,
        gender: gender,
        birthday: birthday,
        location: location,
      );

      if (updated != null) {
        _profile = updated;
        _isUpdating = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = '更新资料失败';
      }
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isUpdating = false;
    notifyListeners();
    return false;
  }

  /// 上传头像
  Future<String?> uploadAvatar(String filePath) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final avatarUrl = await _userService.uploadAvatar(filePath);
      if (avatarUrl != null && _profile != null) {
        _profile = _profile!.copyWith(avatar: avatarUrl);
        notifyListeners();
      }
      _isUpdating = false;
      return avatarUrl;
    } catch (e) {
      _errorMessage = e.toString();
      _isUpdating = false;
      notifyListeners();
      return null;
    }
  }

  /// 修改密码
  Future<bool> changePassword(String oldPassword, String newPassword) async {
    _isUpdating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await _userService.changePassword(oldPassword, newPassword);
      _isUpdating = false;
      notifyListeners();
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      _isUpdating = false;
      notifyListeners();
      return false;
    }
  }

  /// 加载金币记录
  Future<void> loadCoinHistory({int page = 0, int size = 20}) async {
    try {
      final history = await _userService.getCoinHistory(page: page, size: size);
      if (page == 0) {
        _coinHistory = history;
      } else {
        _coinHistory.addAll(history);
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  /// 清除用户数据
  void clear() {
    _profile = null;
    _coinHistory = [];
    _errorMessage = null;
    notifyListeners();
  }
}
