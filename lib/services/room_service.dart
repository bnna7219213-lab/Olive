import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/server_config.dart';
import '../models/room_model.dart';

/// 房间服务 - 处理房间的 CRUD 操作
/// 连接后端 Spring Boot API
class RoomService {
  final Dio _dio;

  RoomService({Dio? dio})
      : _dio = dio ?? Dio() {
    _dio.options.baseUrl = ServerConfig.apiBaseUrl;
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 15);
  }

  /// 设置认证 Token
  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  /// 清除认证 Token
  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }

  /// 获取房间列表
  Future<List<Room>> getRoomList({
    int page = 0,
    int size = 20,
    String? tag,
    String? keyword,
  }) async {
    try {
      final response = await _dio.get('/rooms', queryParameters: {
        'page': page,
        'size': size,
        if (tag != null) 'tag': tag,
        if (keyword != null) 'keyword': keyword,
      });

      if (response.statusCode == 200) {
        final data = response.data;
        // 后端返回格式: ApiResponse<Page<RoomResponse>>
        final content = data['data']?['content'] as List? ?? [];
        return content.map((json) => _parseRoom(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getRoomList error: $e');
      return [];
    }
  }

  /// 获取指定圈子的房间列表（圈内直播）
  Future<List<Room>> getCircleRooms(String circleId) async {
    try {
      final response = await _dio.get('/rooms/circle/$circleId');

      if (response.statusCode == 200) {
        final data = response.data;
        final list = data['data'] as List? ?? [];
        return list.map((json) => _parseRoom(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getCircleRooms error: $e');
      return [];
    }
  }

  /// 获取热门房间列表
  Future<List<Room>> getHotRooms({int limit = 10}) async {
    try {
      final response = await _dio.get('/rooms', queryParameters: {
        'page': 0,
        'size': limit,
        'sort': 'currentOnline,desc',
      });

      if (response.statusCode == 200) {
        final data = response.data;
        final content = data['data']?['content'] as List? ?? [];
        return content.map((json) => _parseRoom(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getHotRooms error: $e');
      return [];
    }
  }

  /// 获取房间详情
  Future<Room?> getRoomDetail(String roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId');

      if (response.statusCode == 200) {
        final data = response.data;
        return _parseRoom(data['data']);
      }

      return null;
    } catch (e) {
      debugPrint('getRoomDetail error: $e');
      return null;
    }
  }

  /// 创建房间
  /// 返回 (Room, streamKey) 元组
  Future<CreateRoomResult?> createRoom(CreateRoomRequest request) async {
    try {
      final response = await _dio.post('/rooms', data: request.toJson());

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data['data'] as Map<String, dynamic>;
        final room = _parseRoom(data['room']);
        final streamKey = data['streamKey'] as String?;

        return CreateRoomResult(room: room, streamKey: streamKey);
      }

      return null;
    } catch (e) {
      debugPrint('createRoom error: $e');
      return null;
    }
  }

  /// 开播
  /// 调用后端 API 将房间状态改为 LIVE
  Future<Room?> startLive(String roomId) async {
    try {
      final response = await _dio.post('/rooms/$roomId/start');

      if (response.statusCode == 200) {
        return _parseRoom(response.data['data']);
      }

      return null;
    } catch (e) {
      debugPrint('startLive error: $e');
      return null;
    }
  }

  /// 结束直播
  Future<Room?> stopLive(String roomId) async {
    try {
      final response = await _dio.post('/rooms/$roomId/stop');

      if (response.statusCode == 200) {
        return _parseRoom(response.data['data']);
      }

      return null;
    } catch (e) {
      debugPrint('stopLive error: $e');
      return null;
    }
  }

  /// 更新房间信息（仅房主）
  Future<bool> updateRoom(String roomId, Map<String, dynamic> updates) async {
    try {
      final response = await _dio.patch('/rooms/$roomId', data: updates);
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('updateRoom error: $e');
      return false;
    }
  }

  /// 删除房间（仅房主）
  Future<bool> deleteRoom(String roomId) async {
    try {
      final response = await _dio.delete('/rooms/$roomId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('deleteRoom error: $e');
      return false;
    }
  }

  /// 加入房间
  Future<bool> joinRoom(String roomId, {String? password}) async {
    try {
      final response = await _dio.post('/rooms/$roomId/join', data: {
        if (password != null) 'password': password,
      });
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('joinRoom error: $e');
      return false;
    }
  }

  /// 离开房间
  Future<bool> leaveRoom(String roomId) async {
    try {
      final response = await _dio.post('/rooms/$roomId/leave');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('leaveRoom error: $e');
      return false;
    }
  }

  /// 获取房间参与者列表
  Future<List<RoomParticipant>> getParticipants(String roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId/members');

      if (response.statusCode == 200) {
        final data = response.data['data'] as List? ?? [];
        return data.map((json) => RoomParticipant.fromJson(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getParticipants error: $e');
      return [];
    }
  }

  /// 获取房间麦位
  Future<List<SeatState>> getRoomSeats(String roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId/seats');

      if (response.statusCode == 200) {
        final data = response.data['data'] as List? ?? [];
        return data.map((json) => SeatState.fromJson(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getRoomSeats error: $e');
      return [];
    }
  }

  /// 申请上麦
  Future<bool> applyForMic(String roomId, {int? seatIndex}) async {
    try {
      final response = await _dio.post('/rooms/$roomId/mic-apply', data: {
        if (seatIndex != null) 'seatIndex': seatIndex,
      });
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('applyForMic error: $e');
      return false;
    }
  }

  /// 下麦
  Future<bool> leaveMic(String roomId) async {
    try {
      final response = await _dio.post('/rooms/$roomId/mic-leave');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('leaveMic error: $e');
      return false;
    }
  }

  /// 获取我的房间列表
  Future<List<Room>> getMyRooms() async {
    try {
      final response = await _dio.get('/rooms/my');

      if (response.statusCode == 200) {
        final data = response.data['data'] as List? ?? [];
        return data.map((json) => _parseRoom(json)).toList();
      }

      return [];
    } catch (e) {
      debugPrint('getMyRooms error: $e');
      return [];
    }
  }

  /// 获取在线人数
  Future<int> getOnlineCount(String roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId/online-count');

      if (response.statusCode == 200) {
        return response.data['data']?['visibleCount'] as int? ?? 0;
      }

      return 0;
    } catch (e) {
      return 0;
    }
  }

  /// 从后端 JSON 解析房间对象
  Room _parseRoom(Map<String, dynamic> json) {
    return Room(
      id: json['roomId'] as String? ?? json['id'] as String,
      name: json['name'] as String? ?? '',
      tag: json['tag'] as String?,
      ownerId: (json['ownerId'] ?? json['owner_id']).toString(),
      ownerName: json['ownerName'] as String? ?? json['owner_name'] as String? ?? '',
      access: RoomAccess.values.firstWhere(
        (e) => e.name == json['access'],
        orElse: () => RoomAccess.public,
      ),
      maxSpeakers: json['maxSpeakers'] as int? ?? 8,
      isLive: json['status'] == 'LIVE',
      status: json['status'] as String?,
      title: json['title'] as String?,
      coverUrl: json['coverUrl'] as String?,
      streamKey: json['streamKey'] as String?,
      audienceCount: json['currentOnline'] as int?,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      circleId: json['circleId'] as String?,
      visibilityLevel: json['visibilityLevel'] as String?,
      masked: json['masked'] as bool? ?? false,
      maskReason: json['maskReason'] as String?,
      accessible: json['accessible'] as bool? ?? true,
    );
  }

  /// 释放资源
  void dispose() {
    _dio.close();
  }
}

/// 创建房间结果
class CreateRoomResult {
  final Room room;
  final String? streamKey;

  const CreateRoomResult({required this.room, this.streamKey});
}


