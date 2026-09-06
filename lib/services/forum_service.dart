/// 论坛服务 - 处理论坛帖子和评论相关功能
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../core/auth_storage.dart';
import '../models/forum_model.dart';

class ForumService {
  final String baseUrl = ApiConfig.baseUrl;
  final AuthStorage _authStorage = AuthStorage();

  /// 获取帖子列表
  Future<Map<String, dynamic>> getPosts({
    String? category,
    int page = 0,
    int size = 20,
  }) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return {};

    try {
      String url = '$baseUrl/api/forum/posts?page=$page&size=$size';
      if (category != null && category.isNotEmpty && category != 'ALL') {
        url += '&category=$category';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] ?? {};
        }
      }
      return {};
    } catch (e) {
      print('ForumService.getPosts error: $e');
      return {};
    }
  }

  /// 获取精华帖
  Future<Map<String, dynamic>> getEssencePosts({int page = 0, int size = 20}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return {};

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/forum/posts/essence?page=$page&size=$size'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] ?? {};
        }
      }
      return {};
    } catch (e) {
      print('ForumService.getEssencePosts error: $e');
      return {};
    }
  }

  /// 搜索帖子
  Future<Map<String, dynamic>> searchPosts(String keyword, {int page = 0, int size = 20}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return {};

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/forum/posts/search?keyword=$keyword&page=$page&size=$size'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] ?? {};
        }
      }
      return {};
    } catch (e) {
      print('ForumService.searchPosts error: $e');
      return {};
    }
  }

  /// 获取帖子详情
  Future<ForumPost?> getPost(int postId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/forum/posts/$postId'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return ForumPost.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('ForumService.getPost error: $e');
      return null;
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
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/forum/posts'),
        headers: ApiConfig.headers(token),
        body: json.encode({
          'title': title,
          'content': content,
          'category': category ?? 'TALK',
          'imageUrls': imageUrls ?? [],
          'reward': reward,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return ForumPost.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('ForumService.createPost error: $e');
      return null;
    }
  }

  /// 删除帖子
  Future<bool> deletePost(int postId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/forum/posts/$postId'),
        headers: ApiConfig.headers(token),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('ForumService.deletePost error: $e');
      return false;
    }
  }

  /// 获取评论列表
  Future<Map<String, dynamic>> getComments(int postId, {int page = 0, int size = 50}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return {};

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/forum/posts/$postId/comments?page=$page&size=$size'),
        headers: ApiConfig.headers(token),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] ?? {};
        }
      }
      return {};
    } catch (e) {
      print('ForumService.getComments error: $e');
      return {};
    }
  }

  /// 创建评论
  Future<PostComment?> createComment(int postId, String content, {int? parentId, int? replyToUserId}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;

    try {
      final body = <String, dynamic>{'content': content};
      if (parentId != null) body['parentId'] = parentId;
      if (replyToUserId != null) body['replyToUserId'] = replyToUserId;

      final response = await http.post(
        Uri.parse('$baseUrl/api/forum/posts/$postId/comments'),
        headers: ApiConfig.headers(token),
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return PostComment.fromJson(data['data']);
        }
      }
      return null;
    } catch (e) {
      print('ForumService.createComment error: $e');
      return null;
    }
  }

  /// 点赞/取消点赞
  Future<bool> toggleLike(int targetId, String targetType) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/forum/like?targetId=$targetId&targetType=$targetType'),
        headers: ApiConfig.headers(token),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('ForumService.toggleLike error: $e');
      return false;
    }
  }

  /// 收藏/取消收藏
  Future<bool> toggleCollect(int postId) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/forum/collect?postId=$postId'),
        headers: ApiConfig.headers(token),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('ForumService.toggleCollect error: $e');
      return false;
    }
  }
}
