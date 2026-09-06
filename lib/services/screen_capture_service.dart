import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 屏幕采集配置
class ScreenCaptureConfig {
  final String displayId;
  final int width;
  final int height;
  final int frameRate;
  final int bitrate;
  final bool captureAudio;
  final bool showTouches;

  const ScreenCaptureConfig({
    this.displayId = '',
    this.width = 1920,
    this.height = 1080,
    this.frameRate = 30,
    this.bitrate = 4000000,
    this.captureAudio = false,
    this.showTouches = false,
  });

  /// 游戏直播默认配置 (较低分辨率以节省带宽)
  factory ScreenCaptureConfig.forGameStream() {
    return const ScreenCaptureConfig(
      width: 1280,
      height: 720,
      frameRate: 30,
      bitrate: 2500000,
      captureAudio: false,
      showTouches: true,
    );
  }

  /// 高清配置
  factory ScreenCaptureConfig.hd() {
    return const ScreenCaptureConfig(
      width: 1920,
      height: 1080,
      frameRate: 30,
      bitrate: 5000000,
      captureAudio: false,
      showTouches: false,
    );
  }

  ScreenCaptureConfig copyWith({
    String? displayId,
    int? width,
    int? height,
    int? frameRate,
    int? bitrate,
    bool? captureAudio,
    bool? showTouches,
  }) {
    return ScreenCaptureConfig(
      displayId: displayId ?? this.displayId,
      width: width ?? this.width,
      height: height ?? this.height,
      frameRate: frameRate ?? this.frameRate,
      bitrate: bitrate ?? this.bitrate,
      captureAudio: captureAudio ?? this.captureAudio,
      showTouches: showTouches ?? this.showTouches,
    );
  }
}

/// 画中画位置
enum PipPosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  String get name {
    switch (this) {
      case PipPosition.topLeft:
        return 'topLeft';
      case PipPosition.topRight:
        return 'topRight';
      case PipPosition.bottomLeft:
        return 'bottomLeft';
      case PipPosition.bottomRight:
        return 'bottomRight';
    }
  }
}

/// 屏幕采集服务 - 与原生层通信
///
/// MethodChannel: "screen_capture"
/// 
/// 方法:
/// - startCapture: 开始屏幕采集（不带推流）
/// - stopCapture: 停止屏幕采集
/// - startStreaming: 开始屏幕推流
/// - stopStreaming: 停止屏幕推流
/// - updatePipConfig: 更新画中画配置
/// - captureFrame: 捕获当前帧
class ScreenCaptureService {
  static const MethodChannel _methodChannel = MethodChannel('screen_capture');

  // 状态
  bool _isInitialized = false;
  bool _isCapturing = false;
  bool _isStreaming = false;

  // 回调
  Function()? onCaptureStarted;
  Function()? onCaptureStopped;
  Function()? onStreamingStarted;
  Function()? onStreamingStopped;
  Function(String error)? onError;
  Function(Uint8List imageData)? onFrameCaptured;  // 新增：帧数据回调

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 是否正在采集
  bool get isCapturing => _isCapturing;

  /// 是否正在推流
  bool get isStreaming => _isStreaming;

  /// 初始化服务
  Future<void> initialize() async {
    try {
      if (!Platform.isAndroid && !Platform.isIOS) {
        throw UnsupportedError('屏幕采集仅支持 Android 和 iOS');
      }

      // 设置 MethodCallHandler 以接收原生层回调（如 onFrameCaptured）
      _methodChannel.setMethodCallHandler(_handleMethodCall);

      final result = await _methodChannel.invokeMethod<bool>('initialize');
      _isInitialized = result ?? false;

      if (_isInitialized) {
        debugPrint('ScreenCaptureService 初始化成功');
      } else {
        throw Exception('初始化失败');
      }
    } catch (e) {
      debugPrint('ScreenCaptureService 初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }

  /// 开始屏幕采集（不带推流）
  Future<void> startCapture({
    ScreenCaptureConfig config = const ScreenCaptureConfig(),
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_isCapturing) {
      debugPrint('已经在采集中');
      return;
    }

    try {
      final result = await _methodChannel.invokeMethod<bool>('startCapture', {
        'width': config.width,
        'height': config.height,
        'frameRate': config.frameRate,
      });

      if (result == true) {
        _isCapturing = true;
        onCaptureStarted?.call();
        debugPrint('开始屏幕采集: ${config.width}x${config.height} @ ${config.frameRate}fps');
      }
    } catch (e) {
      debugPrint('开始屏幕采集失败: $e');
      onError?.call('开始采集失败: $e');
      rethrow;
    }
  }

  /// 停止屏幕采集
  Future<void> stopCapture() async {
    if (!_isCapturing && !_isStreaming) return;

    try {
      if (_isStreaming) {
        await stopStreaming();
      }

      await _methodChannel.invokeMethod('stopCapture');
      _isCapturing = false;
      onCaptureStopped?.call();
      debugPrint('停止屏幕采集');
    } catch (e) {
      debugPrint('停止屏幕采集失败: $e');
    }
  }

  /// 开始屏幕推流（带画中画支持）
  Future<void> startStreaming({
    required String rtmpUrl,
    ScreenCaptureConfig config = const ScreenCaptureConfig(),
    bool enablePip = false,
    PipPosition pipPosition = PipPosition.topRight,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_isStreaming) {
      debugPrint('已经在推流中');
      return;
    }

    try {
      final result = await _methodChannel.invokeMethod<bool>('startStreaming', {
        'rtmpUrl': rtmpUrl,
        'width': config.width,
        'height': config.height,
        'frameRate': config.frameRate,
        'bitrate': config.bitrate,
        'enablePip': enablePip,
        'pipPosition': pipPosition.name,
      });

      if (result == true) {
        _isStreaming = true;
        _isCapturing = true;
        onStreamingStarted?.call();
        debugPrint('开始屏幕推流: $rtmpUrl');
        debugPrint('画中画: ${enablePip ? "开启" : "关闭"}, 位置: ${pipPosition.name}');
      }
    } catch (e) {
      debugPrint('开始屏幕推流失败: $e');
      onError?.call('开始推流失败: $e');
      rethrow;
    }
  }

  /// 停止屏幕推流
  Future<void> stopStreaming() async {
    if (!_isStreaming) return;

    try {
      await _methodChannel.invokeMethod('stopStreaming');
      _isStreaming = false;
      _isCapturing = false;
      onStreamingStopped?.call();
      debugPrint('停止屏幕推流');
    } catch (e) {
      debugPrint('停止屏幕推流失败: $e');
      onError?.call('停止推流失败: $e');
    }
  }

  /// 更新画中画配置
  Future<void> updatePipConfig({
    bool? enabled,
    PipPosition? position,
    double? width,
    double? height,
  }) async {
    try {
      await _methodChannel.invokeMethod('updatePipConfig', {
        'enabled': enabled,
        'position': position?.name,
        'width': width,
        'height': height,
      });
      debugPrint('画中画配置已更新: enabled=$enabled, position=${position?.name}');
    } catch (e) {
      debugPrint('更新画中画配置失败: $e');
    }
  }

  /// 捕获当前帧
  Future<Uint8List?> captureFrame() async {
    try {
      final result = await _methodChannel.invokeMethod<Uint8List>('captureFrame');
      return result;
    } catch (e) {
      debugPrint('捕获帧失败: $e');
      return null;
    }
  }

  /// 销毁服务
  Future<void> dispose() async {
    await stopCapture();
    await stopStreaming();
    _isInitialized = false;
    onCaptureStarted = null;
    onCaptureStopped = null;
    onStreamingStarted = null;
    onStreamingStopped = null;
    onError = null;
    onFrameCaptured = null;
    debugPrint('ScreenCaptureService 已销毁');
  }

  /// 处理原生层的方法调用（如 onFrameCaptured）
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onFrameCaptured':
        if (call.arguments is Uint8List) {
          final data = call.arguments as Uint8List;
          onFrameCaptured?.call(data);
        }
        break;
      case 'onCaptureError':
        final error = call.arguments as String? ?? 'Unknown error';
        onError?.call(error);
        break;
      case 'onCaptureStarted':
        onCaptureStarted?.call();
        break;
      case 'onCaptureStopped':
        onCaptureStopped?.call();
        break;
    }
  }
}
