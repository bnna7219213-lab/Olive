import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:demo/config/server_config.dart';
import 'rtmp_stream_service.dart';
import 'screen_capture_service.dart';

/// 推流模式枚举
enum StreamMode {
  /// 测试图案推流（FFmpegKit 生成测试图案，保留用于调试验证）
  testPattern,

  /// 完整屏幕采集推流（MediaProjection → MediaCodec → FFmpegKit → RTMP）
  screenCapture,
}

/// 屏幕推流协调器 - 协调屏幕采集、画中画、推流
///
/// 使用示例（完整屏幕推流）：
/// ```dart
/// final coordinator = ScreenStreamCoordinator();
/// await coordinator.startScreenCaptureStreaming(
///   roomId: '123',
///   streamKey: 'abc',
///   enablePip: true,
/// );
/// ```
///
/// 使用示例（测试图案，保留 test 入口）：
/// ```dart
/// await coordinator.startScreenLive(
///   roomId: '123',
///   streamKey: 'abc',
/// );
/// ```
class ScreenStreamCoordinator with ChangeNotifier {
  final ScreenCaptureService _captureService = ScreenCaptureService();
  final RtmpStreamService _rtmpService = RtmpStreamService();

  // 状态
  bool _isStreaming = false;
  bool _isCapturing = false;
  bool _isPipEnabled = false;
  PipPosition _pipPosition = PipPosition.topRight;
  StreamMode _currentMode = StreamMode.testPattern;

  // 配置
  ScreenCaptureConfig _config = ScreenCaptureConfig.forGameStream();

  // 回调
  Function()? onStreamingStarted;
  Function()? onStreamingStopped;  // 修复拼写：Stopped（双 p ）
  Function(String error)? onError;

  /// 是否正在推流
  bool get isStreaming => _isStreaming;

  /// 是否正在采集
  bool get isCapturing => _isCapturing;

  /// 画中画是否启用
  bool get isPipEnabled => _isPipEnabled;

  /// 画中画位置
  PipPosition get pipPosition => _pipPosition;

  /// 当前配置
  ScreenCaptureConfig get config => _config;

  /// 当前推流模式
  StreamMode get currentMode => _currentMode;

  /// 初始化服务
  Future<void> initialize() async {
    await _captureService.initialize();
    await _rtmpService.initialize();
    debugPrint('ScreenStreamCoordinator 初始化成功');
  }

  /// [TEST ENTRY] 开始投屏直播（测试图案推流）
  ///
  /// 保留此方法作为测试入口，使用 FFmpegKit 生成测试图案（testsrc/smptebars）
  /// 验证 RTMP 推流链路是否正常工作。
  /// 完整的屏幕采集推流请使用 [startScreenCaptureStreaming]。
  Future<void> startScreenLive({
    required String roomId,
    required String streamKey,
    ScreenCaptureConfig? config,
    bool enablePip = true,
    PipPosition? pipPosition,
  }) async {
    if (_isStreaming) {
      debugPrint('已经在推流中');
      return;
    }

    _config = config ?? _config;
    _isPipEnabled = enablePip;
    if (pipPosition != null) {
      _pipPosition = pipPosition;
    }

    try {
      // 构建 RTMP 推流地址
      final rtmpUrl = ServerConfig.rtmpUrl(
        app: 'live',
        stream: '${roomId}_$streamKey',
      );

      debugPrint('开始投屏直播: $rtmpUrl');
      debugPrint('配置: ${_config.width}x${_config.height} @ ${_config.frameRate}fps');
      debugPrint('画中画: ${enablePip ? "开启" : "关闭"}, 位置: ${_pipPosition.name}');

      // TODO: 移动端屏幕采集 + FFmpegKit 推流的完整实现
      // 当前方案：
      // 1. 使用原生 ScreenCaptureService 采集屏幕（MediaProjection）
      // 2. 将编码后的 H.264 数据通过 MethodChannel 传回 Dart
      // 3. 使用 RtmpStreamService (FFmpegKit) 推流到 RTMP 服务器
      //
      // 临时方案：使用测试图案验证 RTMP 推流功能
      await _rtmpService.startStreaming(
        input: StreamInput.fromCamera(useFrontCamera: true),
        outputUrl: rtmpUrl,
        videoOptions: VideoEncodingOptions(
          width: _config.width,
          height: _config.height,
          bitrate: (_config.bitrate / 1000).round(),
          maxBitrate: ((_config.bitrate / 1000) * 1.5).round(),
          bufferSize: ((_config.bitrate / 1000) * 2).round(),
          frameRate: _config.frameRate,
          preset: 'ultrafast',
        ),
        audioOptions: AudioEncodingOptions.defaultConfig(),
      );

      _isStreaming = true;
      _isCapturing = true;

      onStreamingStarted?.call();
      notifyListeners();

      debugPrint('投屏直播已启动（测试模式）');
      debugPrint('提示：当前使用测试图案，完整实现请调用 startScreenCaptureStreaming()');
    } catch (e) {
      debugPrint('开始投屏直播失败: $e');
      onError?.call('开始直播失败: $e');
      rethrow;
    }
  }

  // ──────────────────────────────────────────────────────────
  // 完整屏幕采集推流（原生层 MediaProjection + MediaCodec + FFmpegKit）
  // ──────────────────────────────────────────────────────────

  /// 开始完整屏幕采集推流
  ///
  /// 架构链路：MediaProjection → MediaCodec(H.264) → FFmpegKit → RTMP Server
  ///
  /// 流程：
  /// 1. 调用原生 ScreenCapturePlugin.startStreaming
  /// 2. 原生层弹出 MediaProjection 权限授权对话框
  /// 3. 授权成功后，MediaProjection → VirtualDisplay → MediaCodec 编码 → 写入 H.264 文件
  /// 4. FFmpegKit 从 H.264 文件读取并推送到 RTMP 服务器
  Future<void> startScreenCaptureStreaming({
    required String roomId,
    required String streamKey,
    ScreenCaptureConfig? config,
    bool enablePip = false,
    PipPosition? pipPosition,
  }) async {
    if (_isStreaming) {
      debugPrint('已经在推流中');
      return;
    }

    _config = config ?? _config;
    _isPipEnabled = enablePip;
    if (pipPosition != null) {
      _pipPosition = pipPosition;
    }
    _currentMode = StreamMode.screenCapture;

    try {
      // 构建 RTMP 推流地址
      final rtmpUrl = ServerConfig.rtmpUrl(
        app: 'live',
        stream: '${roomId}_$streamKey',
      );

      debugPrint('开始屏幕采集推流: $rtmpUrl');
      debugPrint('配置: ${_config.width}x${_config.height} @ ${_config.frameRate}fps, bitrate=${_config.bitrate}');
      debugPrint('画中画: ${enablePip ? "开启" : "关闭"}, 位置: ${_pipPosition.name}');

      // 调用原生 ScreenCapturePlugin.startStreaming
      // 原生层将弹出 MediaProjection 权限对话框，授权后自动开始推流
      await _captureService.startStreaming(
        rtmpUrl: rtmpUrl,
        config: _config,
        enablePip: enablePip,
        pipPosition: _pipPosition,
      );

      _isStreaming = true;
      _isCapturing = true;

      onStreamingStarted?.call();
      notifyListeners();

      debugPrint('屏幕采集推流已启动（原生层 MediaProjection + MediaCodec + FFmpegKit）');
    } catch (e) {
      debugPrint('开始屏幕采集推流失败: $e');
      onError?.call('开始推流失败: $e');
      rethrow;
    }
  }

  /// 停止屏幕采集推流
  Future<void> stopScreenCaptureStreaming() async {
    if (!_isStreaming && !_isCapturing) return;

    try {
      await _captureService.stopStreaming();
      _isStreaming = false;
      _isCapturing = false;

      onStreamingStopped?.call();
      notifyListeners();

      debugPrint('屏幕采集推流已停止');
    } catch (e) {
      debugPrint('停止屏幕采集推流失败: $e');
      onError?.call('停止推流失败: $e');
    }
  }

  /// 停止投屏直播（兼容两种模式）
  Future<void> stopScreenLive() async {
    if (!_isStreaming && !_isCapturing) return;

    try {
      if (_currentMode == StreamMode.screenCapture) {
        // 完整屏幕采集模式：停止原生推流
        await stopScreenCaptureStreaming();
      } else {
        // 测试图案模式：停止 RtmpStreamService
        if (_isStreaming) {
          await _rtmpService.stopStreaming();
        }
        if (_isCapturing) {
          await _captureService.stopCapture();
        }

        _isStreaming = false;
        _isCapturing = false;

        onStreamingStopped?.call();
        notifyListeners();

        debugPrint('投屏直播已停止');
      }
    } catch (e) {
      debugPrint('停止投屏直播失败: $e');
      onError?.call('停止直播失败: $e');
    }
  }

  /// 切换画中画
  Future<void> togglePip() async {
    _isPipEnabled = !_isPipEnabled;

    try {
      await _captureService.updatePipConfig(
        enabled: _isPipEnabled,
        position: _pipPosition,
      );

      notifyListeners();
      debugPrint('画中画已${_isPipEnabled ? "开启" : "关闭"}');
    } catch (e) {
      debugPrint('切换画中画失败: $e');
      onError?.call('切换画中画失败: $e');
    }
  }

  /// 更新画中画位置
  Future<void> updatePipPosition(PipPosition position) async {
    _pipPosition = position;

    try {
      await _captureService.updatePipConfig(
        enabled: _isPipEnabled,
        position: position,
      );

      notifyListeners();
      debugPrint('画中画位置已更新: ${position.name}');
    } catch (e) {
      debugPrint('更新画中画位置失败: $e');
    }
  }

  /// 更新配置
  Future<void> updateConfig(ScreenCaptureConfig config) async {
    _config = config;
    debugPrint('配置已更新: ${config.width}x${config.height} @ ${config.frameRate}fps');
  }

  /// 销毁服务
  @override
  Future<void> dispose() async {
    await stopScreenLive();
    await _captureService.dispose();
    await _rtmpService.dispose();
    onStreamingStarted = null;
    onStreamingStopped = null;
    onError = null;
    super.dispose();
    debugPrint('ScreenStreamCoordinator 已销毁');
  }
}
