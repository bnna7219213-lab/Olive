import 'package:dio/dio.dart';
import '../models/user_space_model.dart';
import '../core/api_config.dart';

/// 个人空间服务
class UserSpaceService {
  final Dio _dio;

  UserSpaceService() : _dio = Dio(BaseOptions(
    baseUrl: ApiConfig.baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
  ));

  /// 获取用户空间信息
  Future<UserSpace> getUserSpace(String userId) async {
    try {
      final response = await _dio.get('/user/space/$userId');
      if (response.data['code'] == 200) {
        return UserSpace.fromJson(response.data['data']);
      }
      throw Exception(response.data['message'] ?? '获取用户空间失败');
    } on DioException catch (e) {
      throw Exception('网络错误: ${e.message}');
    }
  }

  /// 关注用户
  Future<bool> followUser(String userId) async {
    try {
      final response = await _dio.post('/user/follow/$userId');
      return response.data['code'] == 200;
    } on DioException catch (e) {
      throw Exception('网络错误: ${e.message}');
    }
  }

  /// 取消关注
  Future<bool> unfollowUser(String userId) async {
    try {
      final response = await _dio.delete('/user/follow/$userId');
      return response.data['code'] == 200;
    } on DioException catch (e) {
      throw Exception('网络错误: ${e.message}');
    }
  }

  /// 获取用户的帖子列表
  Future<List<Map<String, dynamic>>> getUserPosts(String userId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/user/space/$userId/posts',
        queryParameters: {'page': page, 'pageSize': pageSize},
      );
      if (response.data['code'] == 200) {
        return List<Map<String, dynamic>>.from(response.data['data']['list']);
      }
      throw Exception(response.data['message'] ?? '获取帖子列表失败');
    } on DioException catch (e) {
      throw Exception('网络错误: ${e.message}');
    }
  }

  /// 获取用户的直播历史
  Future<List<Map<String, dynamic>>> getUserLiveHistory(String userId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/user/space/$userId/lives',
        queryParameters: {'page': page, 'pageSize': pageSize},
      );
      if (response.data['code'] == 200) {
        return List<Map<String, dynamic>>.from(response.data['data']['list']);
      }
      throw Exception(response.data['message'] ?? '获取直播历史失败');
    } on DioException catch (e) {
      throw Exception('网络错误: ${e.message}');
    }
  }
}
