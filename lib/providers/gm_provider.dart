/// GM 控制状态管理
import 'package:flutter/material.dart';
import '../services/gm_service.dart';

/// GM 面板状态
enum GMPanelState {
  loading,
  loaded,
  error,
  noPermission,
}

/// GM Provider - 管理房间GM状态
class GMProvider extends ChangeNotifier {
  final GMService _gmService = GMService();

  // 当前房间ID
  String? _currentRoomId;

  // GM状态
  GMPanelState _state = GMPanelState.loading;
  GMInfo? _gmInfo;
  List<RoomMember> _members = [];
  List<UserRestriction> _restrictions = [];
  List<GMInfo> _roomGMs = [];

  // 错误信息
  String? _errorMessage;

  // 加载状态
  bool _isLoadingMembers = false;
  bool _isProcessingAction = false;

  // Getter
  GMPanelState get state => _state;
  GMInfo? get gmInfo => _gmInfo;
  List<RoomMember> get members => _members;
  List<UserRestriction> get restrictions => _restrictions;
  List<GMInfo> get roomGMs => _roomGMs;
  String? get errorMessage => _errorMessage;
  bool get isLoadingMembers => _isLoadingMembers;
  bool get isProcessingAction => _isProcessingAction;
  bool get hasGMPermission => _gmInfo != null;

  /// 普通成员（隐身GM不显示）
  List<RoomMember> get visibleMembers =>
      _members.where((m) => !m.isInvisible).toList();

  /// 隐身GM列表
  List<RoomMember> get invisibleGMs =>
      _members.where((m) => m.isInvisible).toList();

  /// 有活跃限制的用户
  List<RoomMember> get restrictedMembers => _members.where((m) =>
      m.isMuted || m.isGiftBanned || m.isMicBanned || m.isEnterBanned).toList();

  /// 在线人数
  int get onlineCount => visibleMembers.where((m) => m.isOnline).length;

  /// 初始化 - 检查GM权限
  Future<void> initGM(String roomId) async {
    _currentRoomId = roomId;
    _state = GMPanelState.loading;
    notifyListeners();

    try {
      _gmInfo = await _gmService.checkGMStatus(roomId);
      if (_gmInfo != null) {
        _state = GMPanelState.loaded;
        // 加载成员列表
        await loadMembers();
        await loadRestrictions();
        await loadGMs();
      } else {
        _state = GMPanelState.noPermission;
      }
    } catch (e) {
      _state = GMPanelState.error;
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// 加载房间成员
  Future<void> loadMembers() async {
    if (_currentRoomId == null) return;

    _isLoadingMembers = true;
    notifyListeners();

    try {
      _members = await _gmService.getRoomMembers(_currentRoomId!);
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoadingMembers = false;
    notifyListeners();
  }

  /// 加载限制记录
  Future<void> loadRestrictions() async {
    if (_currentRoomId == null) return;

    try {
      _restrictions = await _gmService.getRestrictions(_currentRoomId!);
    } catch (e) {
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// 加载GM列表
  Future<void> loadGMs() async {
    if (_currentRoomId == null) return;

    try {
      _roomGMs = await _gmService.getRoomGMs(_currentRoomId!);
    } catch (e) {
      _errorMessage = e.toString();
    }

    notifyListeners();
  }

  /// 踢出用户
  Future<bool> kickUser(RoomMember member, {String? reason}) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.kickUser(
      _currentRoomId!,
      member.userId,
      reason: reason,
    );

    if (success) {
      // 从列表移除
      _members.removeWhere((m) => m.userId == member.userId);
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 禁言用户
  Future<bool> muteUser(RoomMember member, {String? reason, int? durationMinutes}) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.restrictUser(
      _currentRoomId!,
      RestrictUserRequest(
        targetUserId: member.userId,
        type: RestrictionType.mute,
        reason: reason,
        durationMinutes: durationMinutes,
      ),
    );

    if (success) {
      await loadMembers(); // 重新加载成员状态
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 禁止送礼
  Future<bool> banGift(RoomMember member, {String? reason, int? durationMinutes}) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.restrictUser(
      _currentRoomId!,
      RestrictUserRequest(
        targetUserId: member.userId,
        type: RestrictionType.banGift,
        reason: reason,
        durationMinutes: durationMinutes,
      ),
    );

    if (success) {
      await loadMembers();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 禁止上麦
  Future<bool> banMic(RoomMember member, {String? reason, int? durationMinutes}) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.restrictUser(
      _currentRoomId!,
      RestrictUserRequest(
        targetUserId: member.userId,
        type: RestrictionType.banMic,
        reason: reason,
        durationMinutes: durationMinutes,
      ),
    );

    if (success) {
      await loadMembers();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 禁止进入
  Future<bool> banEnter(RoomMember member, {String? reason, int? durationMinutes}) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.restrictUser(
      _currentRoomId!,
      RestrictUserRequest(
        targetUserId: member.userId,
        type: RestrictionType.banEnter,
        reason: reason,
        durationMinutes: durationMinutes,
      ),
    );

    if (success) {
      await loadMembers();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 任命新GM
  Future<bool> appointGM(int userId) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.appointGM(_currentRoomId!, userId);

    if (success) {
      await loadGMs();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 撤销GM
  Future<bool> revokeGM(int userId) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.revokeGM(_currentRoomId!, userId);

    if (success) {
      await loadGMs();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 解除限制
  Future<bool> removeRestriction(int restrictionId) async {
    if (_currentRoomId == null) return false;

    _isProcessingAction = true;
    notifyListeners();

    bool success = await _gmService.removeRestriction(_currentRoomId!, restrictionId);

    if (success) {
      _restrictions.removeWhere((r) => r.id == restrictionId);
      await loadMembers();
    }

    _isProcessingAction = false;
    notifyListeners();
    return success;
  }

  /// 刷新所有数据
  Future<void> refresh() async {
    await loadMembers();
    await loadRestrictions();
    await loadGMs();
  }

  /// 清理状态
  void clear() {
    _currentRoomId = null;
    _state = GMPanelState.loading;
    _gmInfo = null;
    _members = [];
    _restrictions = [];
    _roomGMs = [];
    _errorMessage = null;
    notifyListeners();
  }
}
