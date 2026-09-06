import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'screen_capture_service.dart';

/// 游戏画面采集服务 - 集成屏幕录制和摄像头画中画
class GameCaptureService {
  // 屏幕录制服务
  ScreenCaptureService? _screenCapture;
  Uint8List? _lastGameFrame;

  bool _isInitialized = false;
  bool _isCapturing = false;

  // 画中画配置
  PictureInPictureConfig _pipConfig = const PictureInPictureConfig();
  Uint8List? _overlayImage; // 摄像头覆盖层

  // 回调
  Function(Uint8List combinedFrame)? onFrameCaptured;
  Function(String error)? onError;
  Function()? onCaptureStarted;
  Function()? onCaptureStopped;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 是否正在采集
  bool get isCapturing => _isCapturing;

  /// 最后的游戏画面
  Uint8List? get lastGameFrame => _lastGameFrame;

  /// 画中画配置
  PictureInPictureConfig get pipConfig => _pipConfig;

  /// 初始化游戏采集服务
  Future<void> initialize({
    ScreenCaptureConfig? screenConfig,
    PictureInPictureConfig? pipConfig,
  }) async {
    try {
      // 初始化屏幕录制
      _screenCapture = ScreenCaptureService();
      await _screenCapture!.initialize();

      // 设置配置
      if (pipConfig != null) {
        _pipConfig = pipConfig;
      }

      // 设置屏幕录制回调
      _screenCapture!.onFrameCaptured = _onScreenFrameCaptured;
      _screenCapture!.onError = (e) => onError?.call(e);

      _isInitialized = true;
      debugPrint('GameCaptureService 初始化成功');
    } catch (e) {
      debugPrint('GameCaptureService 初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }

  /// 屏幕帧回调
  void _onScreenFrameCaptured(Uint8List imageData) {
    _lastGameFrame = imageData;

    // 如果有画中画,合成画面
    if (_pipConfig.enabled && _overlayImage != null) {
      _compositeFrames(imageData, _overlayImage!);
    } else {
      onFrameCaptured?.call(imageData);
    }
  }

  /// 合成游戏画面和摄像头画面
  Future<Uint8List> _compositeFrames(
    Uint8List gameFrame,
    Uint8List overlayFrame,
  ) async {
    // 实际实现需要在原生层处理
    // 这里返回原始游戏帧
    return gameFrame;
  }

  /// 开始游戏画面采集
  /// [displayId] - 屏幕ID
  /// [includeCamera] - 是否包含摄像头画中画
  Future<void> startCapture({
    String? displayId,
    bool includeCamera = true,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_isCapturing) {
      debugPrint('已经在采集中');
      return;
    }

    try {
      // 更新画中画配置
      _pipConfig = _pipConfig.copyWith(enabled: includeCamera);

      // 如果需要摄像头覆盖,请求摄像头权限
      if (includeCamera) {
        final cameraStatus = await Permission.camera.request();
        if (!cameraStatus.isGranted) {
          debugPrint('摄像头权限未授权,仅采集游戏画面');
          _pipConfig = _pipConfig.copyWith(enabled: false);
        } else {
          await _captureOverlayCamera();
        }
      }

      // 开始屏幕采集
      await _screenCapture?.startCapture(
        config: ScreenCaptureConfig.forGameStream().copyWith(
          displayId: displayId ?? '',
        ),
      );

      _isCapturing = true;
      onCaptureStarted?.call();
      debugPrint('开始游戏画面采集');
    } catch (e) {
      debugPrint('开始采集失败: $e');
      onError?.call('开始采集失败: $e');
      rethrow;
    }
  }

  /// 采集摄像头覆盖画面
  Future<void> _captureOverlayCamera() async {
    try {
      // 使用flutter_webrtc获取摄像头画面
      // 这里需要根据实际需求实现
      debugPrint('采集摄像头覆盖画面');
    } catch (e) {
      debugPrint('摄像头采集失败: $e');
    }
  }

  /// 停止采集
  Future<void> stopCapture() async {
    if (!_isCapturing) return;

    try {
      await _screenCapture?.stopCapture();
      _overlayImage = null;
      _isCapturing = false;
      onCaptureStopped?.call();
      debugPrint('停止游戏画面采集');
    } catch (e) {
      debugPrint('停止采集失败: $e');
    }
  }

  /// 设置画中画配置
  Future<void> setPipConfig(PictureInPictureConfig config) async {
    _pipConfig = config;
    debugPrint('画中画配置已更新: ${config.position}');
  }

  /// 更新画中画位置
  Future<void> updatePipPosition(PipPosition position) async {
    _pipConfig = _pipConfig.copyWith(position: position);
    debugPrint('画中画位置已更新: $position');
  }

  /// 更新画中画大小
  Future<void> updatePipSize(double width, double height) async {
    _pipConfig = _pipConfig.copyWith(
      width: width,
      height: height,
    );
    debugPrint('画中画大小已更新: ${width}x$height');
  }

  /// 隐藏/显示画中画
  Future<void> setPipVisible(bool visible) async {
    _pipConfig = _pipConfig.copyWith(visible: visible);
    debugPrint('画中画可见性: $visible');
  }

  /// 切换画中画位置
  Future<void> togglePipPosition() async {
    final newPosition = _pipConfig.position == PipPosition.topRight
        ? PipPosition.bottomLeft
        : PipPosition.topRight;
    await updatePipPosition(newPosition);
  }

  /// 获取当前游戏画面
  Future<Uint8List?> getCurrentFrame() async {
    return await _screenCapture?.captureFrame();
  }

  /// 设置摄像头覆盖层
  Future<void> setOverlayImage(Uint8List image) async {
    _overlayImage = image;
  }

  /// 销毁服务
  Future<void> dispose() async {
    await stopCapture();
    await _screenCapture?.dispose();
    _screenCapture = null;
    _overlayImage = null;
    _lastGameFrame = null;
    _isInitialized = false;
    debugPrint('GameCaptureService 已销毁');
  }
}

/// 画中画配置
class PictureInPictureConfig {
  final bool enabled;
  final PipPosition position;
  final double x;
  final double y;
  final double width;
  final double height;
  final double opacity;
  final int borderRadius;
  final bool visible;
  final bool draggable;
  final bool showBorder;
  final int borderColor;

  const PictureInPictureConfig({
    this.enabled = true,
    this.position = PipPosition.topRight,
    this.x = 16,
    this.y = 16,
    this.width = 180,
    this.height = 320,
    this.opacity = 1.0,
    this.borderRadius = 12,
    this.visible = true,
    this.draggable = true,
    this.showBorder = true,
    this.borderColor = 0xFFFFFFFF,
  });

  factory PictureInPictureConfig.defaultRight() {
    return const PictureInPictureConfig(
      enabled: true,
      position: PipPosition.topRight,
      x: 16,
      y: 16,
      width: 180,
      height: 320,
    );
  }

  factory PictureInPictureConfig.defaultLeft() {
    return const PictureInPictureConfig(
      enabled: true,
      position: PipPosition.topLeft,
      x: 16,
      y: 16,
      width: 180,
      height: 320,
    );
  }

  PictureInPictureConfig copyWith({
    bool? enabled,
    PipPosition? position,
    double? x,
    double? y,
    double? width,
    double? height,
    double? opacity,
    int? borderRadius,
    bool? visible,
    bool? draggable,
    bool? showBorder,
    int? borderColor,
  }) {
    return PictureInPictureConfig(
      enabled: enabled ?? this.enabled,
      position: position ?? this.position,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      opacity: opacity ?? this.opacity,
      borderRadius: borderRadius ?? this.borderRadius,
      visible: visible ?? this.visible,
      draggable: draggable ?? this.draggable,
      showBorder: showBorder ?? this.showBorder,
      borderColor: borderColor ?? this.borderColor,
    );
  }
}

/// 画中画位置
enum PipPosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  topCenter,
  bottomCenter,
}

extension PipPositionExtension on PipPosition {
  String get label {
    switch (this) {
      case PipPosition.topLeft:
        return '左上';
      case PipPosition.topRight:
        return '右上';
      case PipPosition.bottomLeft:
        return '左下';
      case PipPosition.bottomRight:
        return '右下';
      case PipPosition.topCenter:
        return '顶部居中';
      case PipPosition.bottomCenter:
        return '底部居中';
    }
  }

  Alignment get alignment {
    switch (this) {
      case PipPosition.topLeft:
        return Alignment.topLeft;
      case PipPosition.topRight:
        return Alignment.topRight;
      case PipPosition.bottomLeft:
        return Alignment.bottomLeft;
      case PipPosition.bottomRight:
        return Alignment.bottomRight;
      case PipPosition.topCenter:
        return Alignment.topCenter;
      case PipPosition.bottomCenter:
        return Alignment.bottomCenter;
    }
  }
}

/// 游戏采集模式
enum GameCaptureMode {
  screenOnly, // 仅屏幕
  screenWithCamera, // 屏幕+摄像头
  cameraOnly, // 仅摄像头
}

extension GameCaptureModeExtension on GameCaptureMode {
  String get label {
    switch (this) {
      case GameCaptureMode.screenOnly:
        return '仅屏幕';
      case GameCaptureMode.screenWithCamera:
        return '屏幕+摄像头';
      case GameCaptureMode.cameraOnly:
        return '仅摄像头';
    }
  }

  String get description {
    switch (this) {
      case GameCaptureMode.screenOnly:
        return '仅采集游戏画面';
      case GameCaptureMode.screenWithCamera:
        return '采集游戏画面+摄像头覆盖';
      case GameCaptureMode.cameraOnly:
        return '仅采集摄像头画面';
    }
  }
}
