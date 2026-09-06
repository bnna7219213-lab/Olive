import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/circle_model.dart';
import '../models/room_model.dart';
import '../services/circle_service.dart';
import 'app_providers.dart';

/// 圈层 Provider 实例
final circleProvider = ChangeNotifierProvider<CircleNotifier>((ref) => CircleNotifier(ref));

class CircleNotifier extends ChangeNotifier {
  final Ref _ref;
  final CircleService _circleService = CircleService();

  CircleNotifier(this._ref);

  // 我的圈列表
  List<Circle> _myCircles = [];
  // 搜索结果
  List<Circle> _searchResults = [];
  // 当前查看的圈详情
  Circle? _currentCircle;
  // 当前圈的成员列表
  List<CircleMember> _members = [];
  // 待审批的申请列表
  List<CircleApplication> _pendingApplications = [];
  // 当前圈的活跃直播房间
  List<Room> _circleRooms = [];
  // 所有已加入圈的活跃直播房间聚合列表
  List<Room> _allCircleRooms = [];

  bool _isLoading = false;
  bool _isLoadingMembers = false;
  bool _isCreating = false;
  bool _isLoadingCircleRooms = false;
  String? _errorMessage;

  // 搜索关键字
  String _searchKeyword = '';

  // Getters
  // 一人一圈约束：用户有且只有一个圈，getOnly 返回唯一的圈或 null
  List<Circle> get myCircles => _myCircles;
  Circle? get onlyCircle => _myCircles.isNotEmpty ? _myCircles.first : null;
  List<Circle> get searchResults => _searchResults;
  Circle? get currentCircle => _currentCircle;
  List<CircleMember> get members => _members;
  List<CircleApplication> get pendingApplications => _pendingApplications;
  List<Room> get circleRooms => _circleRooms;
  List<Room> get allCircleRooms => _allCircleRooms;
  bool get isLoading => _isLoading;
  bool get isLoadingMembers => _isLoadingMembers;
  bool get isCreating => _isCreating;
  bool get isLoadingCircleRooms => _isLoadingCircleRooms;
  String? get errorMessage => _errorMessage;
  String get searchKeyword => _searchKeyword;
  bool get hasMyCircles => _myCircles.isNotEmpty;

  // ============================================================
  // 圈 CRUD
  // ============================================================

  /// 加载我的圈列表
  Future<void> loadMyCircles() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _myCircles = await _circleService.getMyCircles();
      // 加载后自动拉取所有圈的活跃直播
      await _loadAllCircleRooms();
    } catch (e) {
      _errorMessage = '加载失败：$e';
    }

    _isLoading = false;
    notifyListeners();
  }

  // ============================================================
  // 圈内直播管理
  // ============================================================

  /// 加载当前圈的活跃直播房间
  Future<void> loadCircleRooms(String circleId) async {
    _isLoadingCircleRooms = true;
    notifyListeners();

    try {
      final roomService = _ref.read(roomServiceProvider);
      _circleRooms = await roomService.getCircleRooms(circleId);
    } catch (e) {
      _circleRooms = [];
    }

    _isLoadingCircleRooms = false;
    notifyListeners();
  }

  /// 加载所有已加入圈的活跃直播（聚合展示）
  Future<void> _loadAllCircleRooms() async {
    try {
      final roomService = _ref.read(roomServiceProvider);
      final allRooms = <Room>[];
      for (final circle in _myCircles) {
        try {
          final rooms = await roomService.getCircleRooms(circle.id);
          allRooms.addAll(rooms);
        } catch (_) {}
      }
      allRooms.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _allCircleRooms = allRooms;
    } catch (_) {
      _allCircleRooms = [];
    }
  }

  /// 公开的聚合加载方法（供 HomeView 使用）
  Future<void> loadAllCircleRooms() async {
    await _loadAllCircleRooms();
    notifyListeners();
  }

  /// 创建圈
  Future<Circle?> createCircle(CreateCircleRequest request) async {
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final circle = await _circleService.createCircle(request);
      if (circle != null) {
        _myCircles.insert(0, circle);
        notifyListeners();
      } else {
        _errorMessage = '创建失败，请稍后重试';
      }
      return circle;
    } catch (e) {
      _errorMessage = '创建失败：$e';
      return null;
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }

  /// 更新圈信息
  Future<Circle?> updateCircle(
      String circleId, UpdateCircleRequest request) async {
    try {
      final circle = await _circleService.updateCircle(circleId, request);
      if (circle != null) {
        final index = _myCircles.indexWhere((c) => c.id == circleId);
        if (index >= 0) _myCircles[index] = circle;
        if (_currentCircle?.id == circleId) _currentCircle = circle;
        notifyListeners();
      }
      return circle;
    } catch (e) {
      _errorMessage = '更新失败：$e';
      notifyListeners();
      return null;
    }
  }

  /// 获取圈详情
  Future<Circle?> loadCircleDetail(String circleId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _currentCircle = await _circleService.getCircleDetail(circleId);
    } catch (e) {
      _errorMessage = '加载详情失败：$e';
    }

    _isLoading = false;
    notifyListeners();
    return _currentCircle;
  }

  /// 搜索圈
  Future<void> searchCircles(String keyword) async {
    if (keyword.trim().isEmpty) {
      _searchResults = [];
      _searchKeyword = '';
      notifyListeners();
      return;
    }

    _searchKeyword = keyword;
    _isLoading = true;
    notifyListeners();

    try {
      _searchResults = await _circleService.searchCircles(keyword);
    } catch (e) {
      _errorMessage = '搜索失败：$e';
      _searchResults = [];
    }

    _isLoading = false;
    notifyListeners();
  }

  // ============================================================
  // 成员管理
  // ============================================================

  /// 加载成员列表
  Future<void> loadMembers(String circleId) async {
    _isLoadingMembers = true;
    notifyListeners();

    try {
      _members = await _circleService.getMembers(circleId);
    } catch (e) {
      _errorMessage = '加载成员失败：$e';
    }

    _isLoadingMembers = false;
    notifyListeners();
  }

  /// 邀请成员
  Future<bool> inviteMember(
      String circleId, String userId, String? role) async {
    try {
      final success = await _circleService.inviteMember(
          circleId, InviteMemberRequest(userId: userId, role: role));
      if (success) {
        // 刷新成员列表
        await loadMembers(circleId);
        // 刷新圈详情以更新成员数
        await loadCircleDetail(circleId);
      }
      return success;
    } catch (e) {
      _errorMessage = '邀请失败：$e';
      notifyListeners();
      return false;
    }
  }

  /// 申请加入圈
  Future<CircleApplication?> applyToJoin(String circleId,
      {String message = ''}) async {
    try {
      return await _circleService.applyToJoin(circleId, message: message);
    } catch (e) {
      _errorMessage = '申请失败：$e';
      notifyListeners();
      return null;
    }
  }

  /// 审批申请
  Future<bool> approveApplication(
      String circleId, String applicationId, bool approved) async {
    try {
      final success = await _circleService.approveApplication(
          circleId, applicationId, approved);
      if (success) {
        // 从待审批列表中移除
        _pendingApplications
            .removeWhere((a) => a.id == applicationId);
        // 刷新成员列表和圈详情
        await loadMembers(circleId);
        await loadCircleDetail(circleId);
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = '审批失败：$e';
      notifyListeners();
      return false;
    }
  }

  /// 加载待审批申请
  Future<void> loadPendingApplications(String circleId) async {
    try {
      _pendingApplications =
          await _circleService.getPendingApplications(circleId);
      notifyListeners();
    } catch (e) {
      _errorMessage = '加载申请列表失败：$e';
      notifyListeners();
    }
  }

  /// 移除成员
  Future<bool> removeMember(String circleId, String userId) async {
    try {
      final success = await _circleService.removeMember(circleId, userId);
      if (success) {
        _members.removeWhere((m) => m.userId.toString() == userId);
        await loadCircleDetail(circleId);
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = '移除成员失败：$e';
      notifyListeners();
      return false;
    }
  }

  /// 退出圈
  Future<bool> leaveCircle(String circleId) async {
    try {
      final success = await _circleService.leaveCircle(circleId);
      if (success) {
        _myCircles.removeWhere((c) => c.id == circleId);
        if (_currentCircle?.id == circleId) _currentCircle = null;
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = '退出失败：$e';
      notifyListeners();
      return false;
    }
  }

  /// 转让圈主
  Future<bool> transferOwnership(
      String circleId, String newOwnerId) async {
    try {
      final success =
          await _circleService.transferOwnership(circleId, newOwnerId);
      if (success) {
        await loadMyCircles();
        await loadCircleDetail(circleId);
      }
      return success;
    } catch (e) {
      _errorMessage = '转让失败：$e';
      notifyListeners();
      return false;
    }
  }

  /// 清理状态
  void clear() {
    _myCircles = [];
    _searchResults = [];
    _currentCircle = null;
    _members = [];
    _pendingApplications = [];
    _searchKeyword = '';
    _errorMessage = null;
    notifyListeners();
  }

  /// 清除错误信息
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
