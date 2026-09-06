import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/live_type.dart';

/// 视频采集服务 - 负责摄像头管理和视频帧采集
class CameraService {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isInitialized = false;
  int _currentCameraIndex = 0;

  // 预览尺寸
  Size? _previewSize;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 当前摄像头控制器
  CameraController? get controller => _controller;

  /// 当前预览尺寸
  Size? get previewSize => _previewSize;

  /// 可用摄像头列表
  List<CameraDescription> get cameras => _cameras;

  /// 是否使用前置摄像头
  bool get isFrontCamera =>
      _cameras.isNotEmpty &&
      _cameras[_currentCameraIndex].lensDirection == CameraLensDirection.front;

  /// 初始化摄像头服务
  Future<void> initialize({
    VideoResolution resolution = VideoResolution.hd720,
    int frameRate = 30,
    bool forceFrontCamera = true,
  }) async {
    try {
      // 获取可用摄像头列表
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw CameraException('noCameras', '设备没有可用的摄像头');
      }

      // 选择前置或后置摄像头
      _currentCameraIndex = _cameras.indexWhere(
        (cam) => cam.lensDirection ==
            (forceFrontCamera
                ? CameraLensDirection.front
                : CameraLensDirection.back),
      );
      if (_currentCameraIndex == -1) _currentCameraIndex = 0;

      // 创建摄像头控制器
      await _setupController(
        resolution: resolution,
        frameRate: frameRate,
      );
    } catch (e) {
      debugPrint('CameraService 初始化失败: $e');
      rethrow;
    }
  }

  /// 设置摄像头控制器
  Future<void> _setupController({
    required VideoResolution resolution,
    required int frameRate,
  }) async {
    // 销毁旧控制器
    await _controller?.dispose();

    final camera = _cameras[_currentCameraIndex];

    _controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: true,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await _controller!.initialize();

      // 配置帧率
      await _controller!.setFlashMode(FlashMode.off);

      _isInitialized = true;
      _previewSize = _controller!.value.previewSize;
    } catch (e) {
      debugPrint('摄像头控制器初始化失败: $e');
      _isInitialized = false;
      rethrow;
    }
  }

  /// 切换前后摄像头
  Future<void> switchCamera({
    VideoResolution resolution = VideoResolution.hd720,
    int frameRate = 30,
  }) async {
    if (_cameras.length < 2) return;

    _currentCameraIndex = (_currentCameraIndex + 1) % _cameras.length;

    await _setupController(
      resolution: resolution,
      frameRate: frameRate,
    );
  }

  /// 切换到指定摄像头
  Future<void> switchToCamera(
    int index, {
    VideoResolution resolution = VideoResolution.hd720,
    int frameRate = 30,
  }) async {
    if (index < 0 || index >= _cameras.length) return;
    if (index == _currentCameraIndex) return;

    _currentCameraIndex = index;

    await _setupController(
      resolution: resolution,
      frameRate: frameRate,
    );
  }

  /// 设置闪光灯模式
  Future<void> setFlashMode(FlashMode mode) async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.setFlashMode(mode);
    } catch (e) {
      debugPrint('设置闪光灯失败: $e');
    }
  }

  /// 设置缩放级别
  Future<void> setZoomLevel(double zoom) async {
    if (_controller == null || !_isInitialized) return;
    try {
      final minZoom = await _controller!.getMinZoomLevel();
      final maxZoom = await _controller!.getMaxZoomLevel();
      await _controller!.setZoomLevel(
        zoom.clamp(minZoom, maxZoom),
      );
    } catch (e) {
      debugPrint('设置缩放失败: $e');
    }
  }

  /// 设置对焦模式
  Future<void> setFocusMode(FocusMode mode) async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.setFocusMode(mode);
    } catch (e) {
      debugPrint('设置对焦失败: $e');
    }
  }

  /// 设置曝光补偿
  Future<void> setExposureCompensation(double value) async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.setExposureOffset(value);
    } catch (e) {
      debugPrint('设置曝光失败: $e');
    }
  }

  /// 开始录制/采集视频帧
  Future<void> startCapture() async {
    if (_controller == null || !_isInitialized) return;
    if (Platform.isAndroid) {
      // Android 使用 ImageProxy 获取视频帧
      // 需要配合 camera 插件的 onStreamFormat
    }
  }

  /// 锁定摄像头方向
  Future<void> lockCaptureOrientation(DeviceOrientation orientation) async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.lockCaptureOrientation(orientation);
    } catch (e) {
      debugPrint('锁定方向失败: $e');
    }
  }

  /// 解锁摄像头方向
  Future<void> unlockCaptureOrientation() async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.unlockCaptureOrientation();
    } catch (e) {
      debugPrint('解锁方向失败: $e');
    }
  }

  /// 获取摄像头信息
  CameraInfo? getCameraInfo() {
    if (_cameras.isEmpty) return null;

    final camera = _cameras[_currentCameraIndex];
    return CameraInfo(
      name: camera.name,
      lensDirection: camera.lensDirection,
      sensorOrientation: camera.sensorOrientation,
      isFrontCamera: isFrontCamera,
    );
  }

  /// 暂停摄像头
  Future<void> pause() async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.pausePreview();
    } catch (e) {
      debugPrint('暂停摄像头失败: $e');
    }
  }

  /// 恢复摄像头
  Future<void> resume() async {
    if (_controller == null || !_isInitialized) return;
    try {
      await _controller!.resumePreview();
    } catch (e) {
      debugPrint('恢复摄像头失败: $e');
    }
  }

  /// 销毁摄像头服务
  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
    _isInitialized = false;
    _cameras = [];
  }
}

/// 摄像头信息
class CameraInfo {
  final String name;
  final CameraLensDirection lensDirection;
  final int sensorOrientation;
  final bool isFrontCamera;

  CameraInfo({
    required this.name,
    required this.lensDirection,
    required this.sensorOrientation,
    required this.isFrontCamera,
  });
}

// 视频分辨率枚举已移到 live_type.dart，这里仅保留 CameraInfo

