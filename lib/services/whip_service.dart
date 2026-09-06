import 'package:dio/dio.dart';
import 'package:demo/config/server_config.dart';

/// WHIP/WHEP 服务 - WebRTC推流协议实现
class WhipService {
  final Dio _dio = Dio();
  
  // 状态回调
  Function(String? error)? onError;
  Function()? onConnected;
  Function()? onDisconnected;
  
  // 当前连接信息
  String? _currentUrl;
  bool _isPublishing = false;
  
  /// 是否正在推流
  bool get isPublishing => _isPublishing;
  
  /// 当前推流URL
  String? get currentUrl => _currentUrl;

  /// 发布推流到 WHIP 端点
  /// [url] SRS WHIP 端点，例如 http://srs-server/rtc/v1/whip/?app=live&stream=livestream
  /// [offer] WebRTC Offer SDP
  Future<WhipPublishResult> publish({
    required String url,
    required String offerSdp,
  }) async {
    try {
      _currentUrl = url;
      _isPublishing = true;
      
      final response = await _dio.post(
        url,
        data: offerSdp,
        options: Options(
          headers: {
            'Content-Type': 'application/sdp',
          },
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        // 返回 Answer SDP
        final answerSdp = response.data as String;
        onConnected?.call();
        return WhipPublishResult(
          success: true,
          answerSdp: answerSdp,
        );
      }
      
      return WhipPublishResult(
        success: false,
        error: '服务器返回状态码: ${response.statusCode}',
      );
    } catch (e) {
      _isPublishing = false;
      final error = 'WHIP Publish Error: $e';
      print(error);
      onError?.call(error);
      return WhipPublishResult(success: false, error: error);
    }
  }
  
  /// 使用ServerConfig配置发布推流
  Future<WhipPublishResult> publishWithConfig({
    required String app,
    required String stream,
    required String offerSdp,
  }) async {
    final url = ServerConfig.whipUrl(app: app, stream: stream);
    return publish(url: url, offerSdp: offerSdp);
  }

  /// 停止 WHIP 推流
  Future<void> unpublish({String? url}) async {
    final targetUrl = url ?? _currentUrl;
    if (targetUrl == null) return;
    
    try {
      await _dio.delete(
        targetUrl,
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      print('WHIP Unpublish Error: $e');
    } finally {
      _isPublishing = false;
      _currentUrl = null;
      onDisconnected?.call();
    }
  }
  
  /// 通过RTMP地址发布（测试用）
  Future<WhipPublishResult> publishToRtmp({
    required String stream,
    required String offerSdp,
  }) async {
    return publishWithConfig(
      app: 'live',
      stream: stream,
      offerSdp: offerSdp,
    );
  }
}

/// WHIP发布结果
class WhipPublishResult {
  final bool success;
  final String? answerSdp;
  final String? error;
  
  const WhipPublishResult({
    required this.success,
    this.answerSdp,
    this.error,
  });
}
