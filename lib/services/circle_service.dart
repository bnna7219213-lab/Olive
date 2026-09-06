/// 圈层服务 - 处理圈 CRUD、成员管理、申请等 API 调用
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../core/auth_storage.dart';
import '../models/circle_model.dart';

class CircleService {
  final String baseUrl = ApiConfig.baseUrl;
  final AuthStorage _authStorage = AuthStorage();

  /// 解析后端响应：{ code: 200, message: "success", data: T }
  T? _parseResponse<T>(http.Response response, T? Function(dynamic) parser) {
    if (response.statusCode != 200) return null;
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final code = json['code'];
      if (code == 200 || json['success'] == true) {
        return parser(json['data']);
      }
      return null;
    } catch (e) {
      print('CircleService._parseResponse error: $e');
      return null;
    }
  }

  /// 通用 GET 请求 (parser 是位置参数)
  Future<T?> _get<T>(String path, T? Function(dynamic) parser) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/circles$path'),
        headers: ApiConfig.headers(token),
      );
      return _parseResponse(response, parser);
    } catch (e) {
      print('CircleService._get error [$path]: $e');
      return null;
    }
  }

  /// 通用 POST 请求
  Future<T?> _post<T>(String path, {Object? body, T? Function(dynamic)? parser}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/circles$path'),
        headers: ApiConfig.headers(token),
        body: body != null ? jsonEncode(body) : null,
      );
      return _parseResponse(response, parser ?? ((_) => null));
    } catch (e) {
      print('CircleService._post error [$path]: $e');
      return null;
    }
  }

  /// 通用 PUT 请求
  Future<T?> _put<T>(String path, {Object? body, T? Function(dynamic)? parser}) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return null;
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/circles$path'),
        headers: ApiConfig.headers(token),
        body: body != null ? jsonEncode(body) : null,
      );
      return _parseResponse(response, parser ?? ((_) => null));
    } catch (e) {
      print('CircleService._put error [$path]: $e');
      return null;
    }
  }

  /// 通用 DELETE 请求
  Future<bool> _delete(String path) async {
    final token = await _authStorage.getAccessToken();
    if (token == null) return false;
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/circles$path'),
        headers: ApiConfig.headers(token),
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return json['code'] == 200 || json['success'] == true;
      }
      return response.statusCode == 204;
    } catch (e) {
      print('CircleService._delete error [$path]: $e');
      return false;
    }
  }

  // ============================================================
  // 圈 CRUD
  // ============================================================

  Future<Circle?> createCircle(CreateCircleRequest request) async {
    return _post<Circle>('', body: request.toJson(),
        parser: (data) => Circle.fromJson(data as Map<String, dynamic>));
  }

  Future<Circle?> updateCircle(String circleId, UpdateCircleRequest request) async {
    return _put<Circle>('/$circleId', body: request.toJson(),
        parser: (data) => Circle.fromJson(data as Map<String, dynamic>));
  }

  Future<List<Circle>> getMyCircles() async {
    final result = await _get<List<Circle>>('/mine', (data) {
      if (data is List) {
        return data.map((e) => Circle.fromJson(e as Map<String, dynamic>)).toList();
      }
      return <Circle>[];
    });
    return result ?? <Circle>[];
  }

  Future<Circle?> getCircleDetail(String circleId) async {
    return _get<Circle>('/$circleId',
        (data) => Circle.fromJson(data as Map<String, dynamic>));
  }

  Future<List<Circle>> searchCircles(String keyword,
      {int page = 0, int size = 20}) async {
    final result = await _get<List<Circle>>(
        '/discover?keyword=$keyword&page=$page&size=$size', (data) {
      if (data is List) {
        return data.map((e) => Circle.fromJson(e as Map<String, dynamic>)).toList();
      }
      return <Circle>[];
    });
    return result ?? <Circle>[];
  }

  // ============================================================
  // 成员管理
  // ============================================================

  Future<bool> inviteMember(String circleId, InviteMemberRequest request) async {
    final result = await _post<bool>('/$circleId/invite',
        body: request.toJson(), parser: (_) => true);
    return result ?? false;
  }

  Future<CircleApplication?> applyToJoin(String circleId,
      {String message = ''}) async {
    return _post<CircleApplication>('/$circleId/apply',
        body: {'message': message},
        parser: (data) => CircleApplication.fromJson(data as Map<String, dynamic>));
  }

  Future<bool> approveApplication(
      String circleId, String applicationId, bool approved) async {
    final result = await _post<bool>(
        '/$circleId/applications/$applicationId?approve=$approved',
        parser: (_) => true);
    return result ?? false;
  }

  Future<bool> removeMember(String circleId, String userId) async {
    return _delete('/$circleId/members/$userId');
  }

  Future<bool> leaveCircle(String circleId) async {
    final result = await _post<bool>('/$circleId/leave', parser: (_) => true);
    return result ?? false;
  }

  Future<bool> transferOwnership(String circleId, String newOwnerId) async {
    final result = await _post<bool>(
        '/$circleId/transfer?newOwnerId=$newOwnerId', parser: (_) => true);
    return result ?? false;
  }

  Future<List<CircleMember>> getMembers(String circleId) async {
    final result = await _get<List<CircleMember>>('/$circleId/members', (data) {
      if (data is List) {
        return data.map((e) => CircleMember.fromJson(e as Map<String, dynamic>)).toList();
      }
      return <CircleMember>[];
    });
    return result ?? <CircleMember>[];
  }

  // ============================================================
  // 圈层管理（V8）
  // ============================================================

  /// 获取自己在圈中的层等级
  Future<int?> getMyTier(String circleId) async {
    return _get<int>('/$circleId/my-tier', (data) {
      return (data as num?)?.toInt() ?? 1;
    });
  }

  /// 设置成员圈层等级（需圈主/管理员权限）
  Future<bool> setMemberTier(String circleId, int targetUserId, int tier) async {
    final result = await _put<bool>(
        '/$circleId/members/$targetUserId/tier',
        body: {'userId': targetUserId, 'tier': tier},
        parser: (_) => true);
    return result ?? false;
  }

  Future<List<CircleApplication>> getPendingApplications(String circleId,
      {int page = 0, int size = 20}) async {
    final result = await _get<List<CircleApplication>>(
        '/$circleId/applications?status=PENDING&page=$page&size=$size', (data) {
      if (data is List) {
        return data.map((e) => CircleApplication.fromJson(e as Map<String, dynamic>)).toList();
      }
      return <CircleApplication>[];
    });
    return result ?? <CircleApplication>[];
  }
}
