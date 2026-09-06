import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_space_model.dart';
import '../models/forum_model.dart';
import '../services/user_space_service.dart';

/// 用户空间服务 Provider
final userSpaceServiceProvider = Provider((ref) => UserSpaceService());

/// 当前查看的用户空间
final userSpaceProvider = StateNotifierProvider<UserSpaceNotifier, AsyncValue<UserSpace?>>((ref) {
  return UserSpaceNotifier(ref.watch(userSpaceServiceProvider));
});

/// 用户空间通知器
class UserSpaceNotifier extends StateNotifier<AsyncValue<UserSpace?>> {
  final UserSpaceService _service;

  UserSpaceNotifier(this._service) : super(const AsyncValue.data(null));

  String? _currentUserId;

  String? get currentUserId => _currentUserId;

  /// 加载用户空间
  Future<void> loadUserSpace(String userId) async {
    _currentUserId = userId;
    state = const AsyncValue.loading();
    
    try {
      final userSpace = await _service.getUserSpace(userId);
      state = AsyncValue.data(userSpace);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// 关注/取消关注
  Future<bool> toggleFollow() async {
    if (_currentUserId == null) return false;
    
    final currentSpace = state.value;
    if (currentSpace == null) return false;

    try {
      bool success;
      if (currentSpace.isFollowing) {
        success = await _service.unfollowUser(_currentUserId!);
      } else {
        success = await _service.followUser(_currentUserId!);
      }

      if (success) {
        // 更新关注状态
        state = AsyncValue.data(currentSpace.copyWith(
          isFollowing: !currentSpace.isFollowing,
          followerCount: currentSpace.isFollowing
              ? currentSpace.followerCount - 1
              : currentSpace.followerCount + 1,
        ));
      }
      return success;
    } catch (e) {
      return false;
    }
  }

  /// 进入直播间
  Future<void> joinLive(BuildContext context) async {
    final currentSpace = state.value;
    if (currentSpace?.currentLive == null) return;

    // TODO: 跳转到直播间
    // Navigator.push(context, MaterialPageRoute(
    //   builder: (context) => RoomView(roomId: currentSpace!.currentLive!.roomId),
    // ));
  }

  void clear() {
    _currentUserId = null;
    state = const AsyncValue.data(null);
  }
}

/// 用户帖子列表
final userPostsProvider = FutureProvider.family<List<ForumPost>, String>((ref, userId) async {
  final service = ref.watch(userSpaceServiceProvider);
  final posts = await service.getUserPosts(userId);
  return posts.map((json) => ForumPost.fromJson(json)).toList();
});

/// 用户直播历史
final userLiveHistoryProvider = FutureProvider.family<List<LiveStatus>, String>((ref, userId) async {
  final service = ref.watch(userSpaceServiceProvider);
  final lives = await service.getUserLiveHistory(userId);
  return lives.map((json) => LiveStatus.fromJson(json)).toList();
});
