import 'package:dio/dio.dart';

/// 服务端配置 - SRS 5.0 服务器配置
///
/// 支持三种环境:
/// - development: 本地 Docker 开发环境 (localhost / 局域网IP)
/// - production: 生产环境 (远程服务器)
/// - mock: 模拟数据 (仅 UI 测试)
///
/// 使用方式: 修改下方 development 环境的 IP 为你的本机局域网 IP
/// 查看本机IP: ipconfig (Windows) / ifconfig (macOS/Linux)
class ServerConfig {
  ServerConfig._();

  // ==================== 当前环境 ====================

  /// 切换环境 (开发/生产/模拟)
  /// 在 main.dart 中根据编译模式或配置选择
  static ServerEnvironment environment = ServerEnvironment.development;

  /// 是否为开发环境
  static bool get isDevelopment => environment == ServerEnvironment.development;

  /// 是否为生产环境
  static bool get isProduction => environment == ServerEnvironment.production;

  /// 是否为模拟环境
  static bool get isMock => environment == ServerEnvironment.mock;

  // ==================== 开发环境配置 (Docker) ====================
  // 修改以下 IP 为你的本机局域网 IP (如 192.168.1.100)
  // 手机和电脑需在同一局域网下

  /// 开发环境 - 后端服务地址
  static const String _devBackendHost = '192.168.1.100';

  /// 开发环境 - SRS 流媒体地址 (与后端同机部署)
  static const String _devSrsHost = '192.168.1.100';

  // ==================== 端口配置 ====================
  // Docker 环境端口映射
  static const int _devRtmpPort = 1935;
  static const int _devHttpApiPort = 1985;
  static const int _devHlsPort = 8080;
  // WebRTC 端口 (8000) 由 SRS 内部使用
  static const int _devBackendPort = 9090;

  // ==================== 动态地址 (生产环境由 API 获取) ====================

  /// 后端服务地址 (可动态设置)
  static String? _overrideBackendHost;
  static int? _overrideBackendPort;

  /// SRS 服务器地址 (可动态设置)
  static String? _overrideSrsHost;

  /// 设置后端服务地址
  static void setBackendConfig({required String host, int? port}) {
    _overrideBackendHost = host;
    _overrideBackendPort = port;
  }

  /// 设置 SRS 服务地址
  static void setSrsConfig({required String host}) {
    _overrideSrsHost = host;
  }

  /// 从后端 API 配置获取服务器地址
  static Future<void> loadFromBackend(String backendBaseUrl) async {
    try {
      final dio = Dio();
      final response = await dio.get('$backendBaseUrl/api/config/servers',
        options: Options(receiveTimeout: const Duration(seconds: 5)),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        _overrideSrsHost = data['srsHost'] as String? ?? _overrideSrsHost;
        // 可以从 API 获取更多配置
      }
    } catch (_) {
      // 加载失败使用默认值
    }
  }

  // ==================== 实际地址获取 ====================

  /// 获取当前 SRS 主机地址
  static String get _srsHost {
    if (_overrideSrsHost != null) return _overrideSrsHost!;
    if (isProduction) return _prodSrsHost;
    return _devSrsHost;
  }

  /// 获取当前后端主机地址
  static String get _backendHost {
    if (_overrideBackendHost != null) return _overrideBackendHost!;
    if (isProduction) return _prodBackendHost;
    return _devBackendHost;
  }

  static int get _backendPort {
    if (_overrideBackendPort != null) return _overrideBackendPort!;
    if (isProduction) return _prodBackendPort;
    return _devBackendPort;
  }

  // ==================== 生产环境配置 (示例) ====================

  /// TODO: 替换为你的生产环境服务器地址
  static const String _prodBackendHost = 'api.your-domain.com';
  static const String _prodSrsHost = 'srs.your-domain.com';
  static const int _prodBackendPort = 443;
  static const bool _prodUseSsl = true;

  // ==================== 后端 API ====================

  /// 后端 API 基础地址
  static String get backendBaseUrl {
    if (isProduction) {
      return '${_prodUseSsl ? "https" : "http"}://$_backendHost';
    }
    return 'http://$_backendHost:$_backendPort';
  }

  /// 后端 API 地址
  static String get apiBaseUrl => '$backendBaseUrl/api';

  /// WebSocket 信令地址
  static String get signalingUrl {
    if (isProduction) {
      return 'wss://$_backendHost/ws';
    }
    return 'ws://$_backendHost:$_backendPort/ws';
  }

  // ==================== RTMP 推流 ====================

  static int get rtmpPort {
    if (isProduction) return 1935;
    return _devRtmpPort;
  }

  /// RTMP 推流地址
  static String rtmpUrl({
    required String app,
    required String stream,
  }) {
    return 'rtmp://$_srsHost:$rtmpPort/$app/$stream';
  }

  /// 模拟 RTMP 地址 (本地测试)
  static String get mockRtmpUrl => 'rtmp://localhost:1935/live/teststream';

  // ==================== WHIP/WHEP (WebRTC) ====================

  static int get whipPort {
    if (isProduction) return 443;
    return _devHttpApiPort;
  }

  static bool get whipSsl => isProduction;

  /// WHIP 推流端点
  static String whipUrl({
    required String app,
    required String stream,
  }) {
    final protocol = whipSsl ? 'https' : 'http';
    return '$protocol://$_srsHost:$whipPort/rtc/v1/whip/?app=$app&stream=$stream';
  }

  /// WHEP 播放端点
  static String whepUrl({
    required String app,
    required String stream,
  }) {
    final protocol = whipSsl ? 'https' : 'http';
    return '$protocol://$_srsHost:$whipPort/rtc/v1/whep/?app=$app&stream=$stream';
  }

  // ==================== HLS / HTTP-FLV 分发 ====================

  static int get hlsPort {
    if (isProduction) return 443;
    return _devHlsPort;
  }

  static bool get hlsSsl => isProduction;

  /// HLS 播放地址
  static String hlsUrl({
    required String app,
    required String stream,
    bool lowLatency = false,
  }) {
    final protocol = hlsSsl ? 'https' : 'http';

    if (lowLatency) {
      // LL-HLS 低延迟
      return '$protocol://$_srsHost:$hlsPort/$app/$stream.flv';
    }

    // 标准 HLS
    return '$protocol://$_srsHost:$hlsPort/$app/$stream.m3u8';
  }

  /// HTTP-FLV 播放地址 (推荐观众端使用)
  static String flvUrl({
    required String app,
    required String stream,
  }) {
    final protocol = hlsSsl ? 'https' : 'http';
    return '$protocol://$_srsHost:$hlsPort/$app/$stream.flv';
  }

  // ==================== SRS HTTP API ====================

  static int get srsApiPort {
    if (isProduction) return 443;
    return _devHttpApiPort;
  }

  /// SRS API 基础地址
  static String get srsApiBaseUrl {
    final protocol = (isProduction) ? 'https' : 'http';
    return '$protocol://$_srsHost:$srsApiPort';
  }

  /// 获取推流列表
  static String get streamsApi => '$srsApiBaseUrl/api/streams';

  /// 获取服务器信息
  static String get serverInfoApi => '$srsApiBaseUrl/api/v1/server';

  /// 获取 SDK 版本
  static String get versionsApi => '$srsApiBaseUrl/api/v1/versions';
}

/// 服务器环境
enum ServerEnvironment {
  /// 开发环境 - 本地 Docker
  development,

  /// 生产环境 - 远程服务器
  production,

  /// 模拟环境 - Mock 数据 (仅 UI 测试)
  mock;
}

/// 流信息
class StreamInfo {
  final String app;
  final String stream;
  final String? rtmpUrl;
  final String? whipUrl;
  final String? hlsUrl;
  final String? flvUrl;
  final int? viewerCount;
  final bool isLive;

  const StreamInfo({
    required this.app,
    required this.stream,
    this.rtmpUrl,
    this.whipUrl,
    this.hlsUrl,
    this.flvUrl,
    this.viewerCount,
    this.isLive = true,
  });

  /// 获取播放地址列表
  List<String> get playUrls {
    final urls = <String>[];
    if (flvUrl != null) urls.add(flvUrl!);
    if (hlsUrl != null) urls.add(hlsUrl!);
    return urls;
  }

  /// 从 API 响应创建
  factory StreamInfo.fromApiResponse(String app, String stream, Map<String, dynamic> data) {
    return StreamInfo(
      app: app,
      stream: stream,
      rtmpUrl: ServerConfig.rtmpUrl(app: app, stream: stream),
      whipUrl: ServerConfig.whipUrl(app: app, stream: stream),
      hlsUrl: ServerConfig.hlsUrl(app: app, stream: stream),
      flvUrl: ServerConfig.flvUrl(app: app, stream: stream),
      viewerCount: data['clients'] as int?,
      isLive: data['publish'] == true,
    );
  }
}
