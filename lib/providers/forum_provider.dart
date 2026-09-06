/// 论坛Provider - 管理论坛帖子状态
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/forum_model.dart';
import '../services/forum_service.dart';

/// Riverpod Provider 实例
final forumProvider = ChangeNotifierProvider<ForumProvider>((ref) => ForumProvider());

class ForumProvider extends ChangeNotifier {
  final ForumService _forumService = ForumService();

  List<ForumPost> _posts = [];
  List<ForumPost> _essencePosts = [];
  ForumPost? _currentPost;
  List<PostComment> _comments = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _currentCategory;
  int _currentPage = 0;
  String? _errorMessage;

  // Getter
  List<ForumPost> get posts => _posts;
  List<ForumPost> get essencePosts => _essencePosts;
  ForumPost? get currentPost => _currentPost;
  List<PostComment> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get currentCategory => _currentCategory;
  String? get errorMessage => _errorMessage;

  /// 加载帖子列表
  Future<void> loadPosts({String? category, bool refresh = false}) async {
    if (refresh) {
      _currentPage = 0;
      _hasMore = true;
      _posts = [];
    }

    if (!_hasMore && !refresh) return;

    _isLoading = _currentPage == 0;
    _isLoadingMore = _currentPage > 0;
    _currentCategory = category;
    notifyListeners();

    try {
      final result = await _forumService.getPosts(
        category: category,
        page: _currentPage,
      );

      if (result.isNotEmpty) {
        final newPosts = (result['posts'] as List?)
            ?.map((e) => ForumPost.fromJson(e))
            .toList() ?? [];

        if (refresh) {
          _posts = newPosts;
        } else {
          _posts.addAll(newPosts);
        }

        _hasMore = result['hasNext'] ?? false;
        _currentPage++;
      } else {
        _hasMore = false;
      }
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    _isLoadingMore = false;
    notifyListeners();
  }

  /// 加载更多帖子
  Future<void> loadMore() async {
    await loadPosts(category: _currentCategory, refresh: false);
  }

  /// 加载精华帖
  Future<void> loadEssencePosts() async {
    try {
      final result = await _forumService.getEssencePosts();
      if (result.isNotEmpty) {
        _essencePosts = (result['posts'] as List?)
            ?.map((e) => ForumPost.fromJson(e))
            .toList() ?? [];
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString();
    }
  }

  /// 搜索帖子
  Future<List<ForumPost>> searchPosts(String keyword) async {
    try {
      final result = await _forumService.searchPosts(keyword);
      if (result.isNotEmpty) {
        return (result['posts'] as List?)
            ?.map((e) => ForumPost.fromJson(e))
            .toList() ?? [];
      }
    } catch (e) {
      _errorMessage = e.toString();
    }
    return [];
  }

  /// 加载帖子详情
  Future<ForumPost?> loadPost(int postId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentPost = await _forumService.getPost(postId);
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
    return _currentPost;
  }

  /// 加载评论
  Future<void> loadComments(int postId) async {
    try {
      final result = await _forumService.getComments(postId);
      if (result.isNotEmpty) {
        _comments = (result['comments'] as List?)
            ?.map((e) => PostComment.fromJson(e))
            .toList() ?? [];
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString();
    }
  }

  /// 创建帖子
  Future<ForumPost?> createPost({
    required String title,
    required String content,
    String? category,
    List<String>? imageUrls,
    int? reward,
  }) async {
    try {
      final post = await _forumService.createPost(
        title: title,
        content: content,
        category: category,
        imageUrls: imageUrls,
        reward: reward,
      );
      if (post != null) {
        _posts.insert(0, post);
        notifyListeners();
      }
      return post;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    }
  }

  /// 删除帖子
  Future<bool> deletePost(int postId) async {
    try {
      final success = await _forumService.deletePost(postId);
      if (success) {
        _posts.removeWhere((p) => p.id == postId);
        if (_currentPost?.id == postId) {
          _currentPost = null;
        }
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    }
  }

  /// 创建评论
  Future<PostComment?> createComment(int postId, String content, {int? parentId, int? replyToUserId}) async {
    try {
      final comment = await _forumService.createComment(
        postId,
        content,
        parentId: parentId,
        replyToUserId: replyToUserId,
      );
      if (comment != null) {
        _comments.add(comment);
        if (_currentPost != null) {
          _currentPost = _currentPost!.copyWith(
            commentCount: _currentPost!.commentCount + 1,
          );
        }
        notifyListeners();
      }
      return comment;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    }
  }

  /// 点赞/取消点赞
  Future<bool> toggleLike(int targetId, String targetType) async {
    try {
      final success = await _forumService.toggleLike(targetId, targetType);
      if (success) {
        if (targetType == 'POST') {
          // 更新帖子点赞状态
          final index = _posts.indexWhere((p) => p.id == targetId);
          if (index >= 0) {
            final post = _posts[index];
            _posts[index] = post.copyWith(
              isLiked: !post.isLiked,
              likeCount: post.isLiked ? post.likeCount - 1 : post.likeCount + 1,
            );
          }
          if (_currentPost?.id == targetId) {
            _currentPost = _currentPost!.copyWith(
              isLiked: !_currentPost!.isLiked,
              likeCount: _currentPost!.isLiked ? _currentPost!.likeCount - 1 : _currentPost!.likeCount + 1,
            );
          }
        } else {
          // 更新评论点赞状态
          final index = _comments.indexWhere((c) => c.id == targetId);
          if (index >= 0) {
            final comment = _comments[index];
            _comments[index] = comment.copyWith(
              isLiked: !comment.isLiked,
              likeCount: comment.isLiked ? comment.likeCount - 1 : comment.likeCount + 1,
            );
          }
        }
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    }
  }

  /// 收藏/取消收藏
  Future<bool> toggleCollect(int postId) async {
    try {
      final success = await _forumService.toggleCollect(postId);
      if (success) {
        final index = _posts.indexWhere((p) => p.id == postId);
        if (index >= 0) {
          final post = _posts[index];
          _posts[index] = post.copyWith(isCollected: !post.isCollected);
        }
        if (_currentPost?.id == postId) {
          _currentPost = _currentPost!.copyWith(isCollected: !_currentPost!.isCollected);
        }
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    }
  }

  /// 清理状态
  void clear() {
    _posts = [];
    _essencePosts = [];
    _currentPost = null;
    _comments = [];
    _currentPage = 0;
    _hasMore = true;
    _errorMessage = null;
    notifyListeners();
  }
}
