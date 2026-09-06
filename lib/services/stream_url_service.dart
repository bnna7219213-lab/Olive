import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/server_config.dart';

/// 推流/播放 URL 管理服务
///
/// 封装推流地址的获取和构建逻辑:
/// 1. 创建房间时从后端获取 streamKey
/// 2. 构建 RTMP 推流地址: rtmp://{host}:1935/live/{roomId}_{streamKey}
/// 3. 构建播放地址: HLS / HTTP-FLV / WHEP
class StreamUrlService {
  final Dio _dio;

  StreamUrlService({Dio? dio}) : _dio = dio ?? Dio();

  /// 服务器配置信息 (从后端获取)
  ServerInfo? serverInfo;

  /// 构建推流 RTMP 地址
  /// [roomId] - 房间 ID
  /// [streamKey] - 推流密钥 (从后端 API 获取)
  /// 格式: rtmp://{srsHost}:1935/live/{roomId}_{streamKey}
  static String buildRtmpPushUrl({
    required String roomId,
    required String streamKey,
  }) {
    return ServerConfig.rtmpUrl(
      app: 'live',
      stream: '${roomId}_$streamKey',
    );
  }

  /// 构建 WHIP 推流 URL (WebRTC)
  static String buildWhipUrl({
    required String roomId,
    required String streamKey,
  }) {
    return ServerConfig.whipUrl(
      app: 'live',
      stream: '${roomId}_$streamKey',
    );
  }

  /// 构建 HLS 播放 URL
  static String buildHlsPlayUrl({
    required String roomId,
    bool lowLatency = true,
  }) {
    return ServerConfig.hlsUrl(
      app: 'live',
      stream: roomId,
      lowLatency: lowLatency,
    );
  }

  /// 构建 HTTP-FLV 播放 URL (推荐, 延迟更低)
  static String buildFlvPlayUrl({
    required String roomId,
  }) {
    return ServerConfig.flvUrl(
      app: 'live',
      stream: roomId,
    );
  }

  /// 构建 WHEP 播放 URL (WebRTC, 延迟最低)
  static String buildWhepUrl({
    required String roomId,
  }) {
    return ServerConfig.whepUrl(
      app: 'live',
      stream: roomId,
    );
  }

  /// 获取推流播放地址信息
  /// 返回所有可用的播放地址
  static StreamPlayUrls getPlayUrls({required String roomId}) {
    return StreamPlayUrls(
      hls: buildHlsPlayUrl(roomId: roomId),
      hlsLowLatency: buildHlsPlayUrl(roomId: roomId, lowLatency: true),
      httpFlv: buildFlvPlayUrl(roomId: roomId),
      whep: buildWhepUrl(roomId: roomId),
    );
  }

  /// 检查 SRS 服务器连通性
  /// 测试 RTMP 端口和 HTTP API 是否可达
  Future<ServerConnectivityResult> checkServerConnectivity() async {
    final results = <String, bool>{};
    final errors = <String>[];

    // 1. 测试后端 API
    try {
      final response = await _dio.get(
        '${ServerConfig.backendBaseUrl}/api/srs/status',
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      results['backend'] = response.statusCode == 200;
    } catch (e) {
      results['backend'] = false;
      errors.add('后端 API 不可达: $e');
    }

    // 2. 测试 SRS HTTP API
    try {
      final response = await _dio.get(
        ServerConfig.serverInfoApi,
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      results['srs'] = response.statusCode == 200;
    } catch (e) {
      results['srs'] = false;
      errors.add('SRS 服务不可达: $e');
    }

    return ServerConnectivityResult(
      results: results,
      errors: errors,
    );
  }

  /// 获取当前推流地址 (带 streamKey)
  /// 调用前需先通过后端 API 获取 streamKey
  static String getCurrentPushUrl({required String roomId, required String? streamKey}) {
    if (streamKey == null || streamKey.isEmpty) {
      debugPrint('⚠️ streamKey 为空，使用模拟推流地址');
      return ServerConfig.mockRtmpUrl;
    }
    return buildRtmpPushUrl(roomId: roomId, streamKey: streamKey);
  }

  void dispose() {
    _dio.close();
  }
}

/// 服务器连接性检测结果
class ServerConnectivityResult {
  final Map<String, bool> results;
  final List<String> errors;

  const ServerConnectivityResult({
    required this.results,
    required this.errors,
  });

  bool get isAllConnected => results.values.every((v) => v);
  bool get isBackendConnected => results['backend'] == true;
  bool get isSrsConnected => results['srs'] == true;

  @override
  String toString() {
    return 'ServerConnectivity{'
        'backend=${results['backend']}, '
        'srs=${results['srs']}, '
        'errors=$errors}';
  }
}

/// 播放地址集合
class StreamPlayUrls {
  final String hls;
  final String hlsLowLatency;
  final String httpFlv;
  final String whep;

  const StreamPlayUrls({
    required this.hls,
    required this.hlsLowLatency,
    required this.httpFlv,
    required this.whep,
  });

  /// 推荐播放地址 (HTTP-FLV 优先)
  String get recommended => httpFlv;

  /// 按延迟从低到高排列的地址列表
  List<PlayUrlOption> get sortedByLatency => [
    PlayUrlOption(protocol: 'HTTP-FLV', url: httpFlv, latencyMs: 1500),
    PlayUrlOption(protocol: 'LL-HLS', url: hlsLowLatency, latencyMs: 3000),
    PlayUrlOption(protocol: 'HLS', url: hls, latencyMs: 8000),
    PlayUrlOption(protocol: 'WHEP', url: whep, latencyMs: 500),
  ];
}

/// 播放地址选项
class PlayUrlOption {
  final String protocol;
  final String url;
  final int latencyMs;

  const PlayUrlOption({
    required this.protocol,
    required this.url,
    required this.latencyMs,
  });

  String get latencyLabel {
    if (latencyMs < 1000) return '<1秒';
    if (latencyMs < 3000) return '~${(latencyMs / 1000).toStringAsFixed(0)}秒';
    return '~${(latencyMs / 1000).toStringAsFixed(0)}秒';
  }
}

/// 服务器配置信息
class ServerInfo {
  final String backendHost;
  final int backendPort;
  final String srsHost;
  final int rtmpPort;
  final int hlsPort;

  const ServerInfo({
    required this.backendHost,
    required this.backendPort,
    required this.srsHost,
    required this.rtmpPort,
    required this.hlsPort,
  });
}
