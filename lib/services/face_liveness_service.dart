import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

/// 活体检测动作类型
enum LivenessActionType {
  shakeHead('shake_head', '摇头'),
  nodHead('nod_head', '点头');

  final String value;
  final String label;
  const LivenessActionType(this.value, this.label);
}

/// 活体检测状态
enum LivenessState {
  idle('idle', '空闲'),
  detecting('detecting', '检测中'),
  actionDetected('action_detected', '动作已检测'),
  success('success', '成功'),
  failed('failed', '失败');

  final String value;
  final String label;
  const LivenessState(this.value, this.label);
}

/// 活体检测结果
class LivenessResult {
  final bool isAlive;
  final LivenessActionType? actionType;
  final String message;
  final List<String> capturedImagePaths;
  final String? videoPath;

  LivenessResult({
    required this.isAlive,
    this.actionType,
    required this.message,
    this.capturedImagePaths = const [],
    this.videoPath,
  });

  factory LivenessResult.success({
    required LivenessActionType actionType,
    required List<String> capturedImagePaths,
    String? videoPath,
  }) {
    return LivenessResult(
      isAlive: true,
      actionType: actionType,
      message: '活体检测成功：已识别${actionType.label}动作',
      capturedImagePaths: capturedImagePaths,
      videoPath: videoPath,
    );
  }

  factory LivenessResult.failure(String message) {
    return LivenessResult(
      isAlive: false,
      message: message,
    );
  }
}

/// 头部姿态数据
class HeadPoseData {
  final double pitch; // X轴旋转（点头）- 上下
  final double yaw; // Y轴旋转（摇头）- 左右
  final double roll; // Z轴旋转 - 倾斜
  final DateTime timestamp;

  HeadPoseData({
    required this.pitch,
    required this.yaw,
    required this.roll,
    required this.timestamp,
  });

  factory HeadPoseData.fromFace(Face face) {
    return HeadPoseData(
      pitch: face.headEulerAngleX ?? 0,
      yaw: face.headEulerAngleY ?? 0,
      roll: face.headEulerAngleZ ?? 0,
      timestamp: DateTime.now(),
    );
  }
}

/// 人脸活体检测服务
/// 通过检测摇头、点头等动态动作来防止静态照片冒充
class FaceLivenessService {
  CameraController? _cameraController;
  FaceDetector? _faceDetector;
  List<CameraDescription> _cameras = [];
  bool _isInitialized = false;
  bool _isDetecting = false;

  // 活体检测相关
  LivenessState _currentState = LivenessState.idle;
  LivenessActionType? _targetAction;
  final List<HeadPoseData> _poseHistory = [];
  final List<String> _capturedImages = [];
  String? _recordedVideoPath;
  Timer? _detectionTimer;
  Timer? _timeoutTimer;
  Timer? _captureTimer;

  // 防竞态标志
  bool _isCapturing = false; // 防重复 takePicture()
  bool _isActionDetected = false; // 防重复动作检测回调
  bool _isStreaming = false; // 跟踪图像流状态

  // 动作检测阈值
  static const double _nodThreshold = 12.0; // 点头角度变化阈值（度）
  static const double _shakeThreshold = 15.0; // 摇头角度变化阈值（度）
  static const int _historyWindowMs = 1500; // 姿态历史窗口（毫秒）
  static const int _detectionTimeoutSec = 30; // 检测超时时间（秒）

  // 回调函数
  Function(LivenessState state)? onStateChanged;
  Function(double progress)? onProgressChanged;
  Function(String message)? onMessage;
  Function(XFile image)? onImageCaptured;

  /// 当前状态
  LivenessState get currentState => _currentState;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 捕获的图片路径列表
  List<String> get capturedImages => List.unmodifiable(_capturedImages);

  /// 录制的视频路径
  String? get recordedVideoPath => _recordedVideoPath;

  /// 初始化服务
  /// 可传入已有的 CameraController 共享使用（避免多 CameraController 冲突）
  Future<void> initialize({CameraController? controller, LivenessActionType? targetAction}) async {
    if (_isInitialized) return;

    _targetAction = targetAction;
    _currentState = LivenessState.idle;

    try {
      if (controller != null) {
        // 使用传入的共享 CameraController
        _cameraController = controller;
      } else {
        // 获取摄像头列表
        _cameras = await availableCameras();
        if (_cameras.isEmpty) {
          throw Exception('设备没有可用的摄像头');
        }

        // 查找前置摄像头
        final frontCamera = _cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
          orElse: () => _cameras.first,
        );

        // 初始化摄像头控制器（高清，启用音频用于视频录制）
        _cameraController = CameraController(
          frontCamera,
          ResolutionPreset.high,
          enableAudio: true,
          imageFormatGroup: ImageFormatGroup.nv21,
        );

        await _cameraController!.initialize();
      }

      // 初始化人脸检测器（启用landmarks和分类）
      final options = FaceDetectorOptions(
        enableLandmarks: true,
        enableContours: true,
        enableClassification: true,
        enableTracking: true,
        performanceMode: FaceDetectorMode.accurate,
      );
      _faceDetector = FaceDetector(options: options);

      _isInitialized = true;
      debugPrint('FaceLivenessService 初始化成功');
    } catch (e) {
      debugPrint('FaceLivenessService 初始化失败: $e');
      await dispose();
      rethrow;
    }
  }

  /// 开始活体检测
  /// 返回检测结果
  Future<LivenessResult> startLivenessDetection({
    LivenessActionType? actionType,
  }) async {
    if (!_isInitialized) {
      return LivenessResult.failure('服务未初始化，请先调用 initialize()');
    }

    if (_isDetecting) {
      debugPrint('检测已在进行中');
      return LivenessResult.failure('检测已在进行中');
    }

    _targetAction = actionType;
    _isDetecting = true;
    _isActionDetected = false;
    _poseHistory.clear();
    _capturedImages.clear();
    _recordedVideoPath = null;
    _setState(LivenessState.detecting);

    // 发送提示消息
    if (_targetAction != null) {
      _notifyMessage('请面向摄像头，执行${_targetAction!.label}动作');
    } else {
      _notifyMessage('请面向摄像头，执行摇头或点头动作');
    }

    // 创建 Completer 用于等待结果
    final completer = Completer<LivenessResult>();

    try {
      // 开始图像流检测
      await _cameraController!.startImageStream(_onImageStream);
      _isStreaming = true;

      // 启动定时拍照（每2秒拍一张，避免并发 takePicture 冲突）
      _captureTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        _captureImageForRecord();
      });

      // 设置检测超时
      _timeoutTimer = Timer(Duration(seconds: _detectionTimeoutSec), () {
        if (_currentState == LivenessState.detecting && !completer.isCompleted) {
          _notifyMessage('检测超时，请重试');
          stopLivenessDetection();
          completer.complete(LivenessResult.failure('检测超时'));
        }
      });

      // 设置动作检测成功回调
      _onLivenessSuccess = (result) {
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      };

      // 等待检测结果
      return completer.future;
    } catch (e) {
      debugPrint('开始活体检测失败: $e');
      _isDetecting = false;
      return LivenessResult.failure('开始活体检测失败: $e');
    }
  }

  /// 活体检测成功回调
  Function(LivenessResult result)? _onLivenessSuccess;

  /// 停止活体检测
  Future<void> stopLivenessDetection() async {
    _isDetecting = false;
    _detectionTimer?.cancel();
    _timeoutTimer?.cancel();
    _captureTimer?.cancel();
    _captureTimer = null;

    // 仅在图像流未停止时调用 stopImageStream
    if (_isStreaming) {
      _isStreaming = false;
      try {
        await _cameraController?.stopImageStream();
      } catch (e) {
        debugPrint('停止图像流失败: $e');
      }
    }

    try {
      // 停止视频录制
      if (_cameraController?.value.isRecordingVideo == true) {
        final videoFile = await _cameraController?.stopVideoRecording();
        _recordedVideoPath = videoFile?.path;
        debugPrint('视频已保存: $_recordedVideoPath');
      }
    } catch (e) {
      debugPrint('停止视频录制失败: $e');
    }
  }

  /// 图像流回调 - 进行人脸检测和活体判断
  void _onImageStream(CameraImage image) {
    if (!_isDetecting || _currentState != LivenessState.detecting) return;

    // 转换 CameraImage 为 InputImage
    _processCameraImage(image);
  }

  /// 处理摄像头图像
  Future<void> _processCameraImage(CameraImage image) async {
    try {
      // 将 CameraImage 转换为 InputImage
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());

      // 根据平台创建 InputImage
      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: imageSize,
          rotation: _getRotation(),
          format: InputImageFormat.nv21,
          bytesPerRow: image.planes[0].bytesPerRow,
        ),
      );

      // 人脸检测
      final faces = await _faceDetector!.processImage(inputImage);

      if (faces.isNotEmpty) {
        // 取第一张人脸
        final face = faces.first;
        _onFaceDetected(face);
      }
    } catch (e) {
      debugPrint('处理图像失败: $e');
    }
  }

  /// 获取摄像头旋转角度
  InputImageRotation _getRotation() {
    if (_cameraController == null) return InputImageRotation.rotation0deg;

    final sensorOrientation =
        _cameraController!.description.sensorOrientation;
    switch (sensorOrientation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  /// 检测到人脸后的处理
  void _onFaceDetected(Face face) {
    if (!_isDetecting || _isActionDetected) return;

    // 记录头部姿态
    final poseData = HeadPoseData.fromFace(face);
    _poseHistory.add(poseData);

    // 清理过期数据
    final now = DateTime.now();
    _poseHistory.removeWhere(
      (data) => now.difference(data.timestamp).inMilliseconds > _historyWindowMs,
    );

    // 检测动作
    _detectAction();
  }

  /// 检测摇头/点头动作
  void _detectAction() {
    if (_poseHistory.length < 5 || _isActionDetected) return; // 需要足够的数据点

    // 计算姿态变化
    final recentPoses = _poseHistory.length > 10
        ? _poseHistory.sublist(_poseHistory.length - 10)
        : _poseHistory;

    // 检测点头动作（pitch变化）
    if (_targetAction == null || _targetAction == LivenessActionType.nodHead) {
      final nodDetected = _detectNodAction(recentPoses);
      if (nodDetected) {
        _onActionDetected(LivenessActionType.nodHead);
        return;
      }
    }

    // 检测摇头动作（yaw变化）
    if (_targetAction == null || _targetAction == LivenessActionType.shakeHead) {
      final shakeDetected = _detectShakeAction(recentPoses);
      if (shakeDetected) {
        _onActionDetected(LivenessActionType.shakeHead);
        return;
      }
    }
  }

  /// 检测点头动作
  /// 点头：pitch 先增大（低头）再减小（抬头），或反之
  bool _detectNodAction(List<HeadPoseData> poses) {
    if (poses.length < 5) return false;

    // 提取 pitch 值
    final pitchValues = poses.map((p) => p.pitch).toList();

    // 计算最大最小值
    final minPitch = pitchValues.reduce(math.min);
    final maxPitch = pitchValues.reduce(math.max);
    final pitchRange = maxPitch - minPitch;

    // 角度变化超过阈值
    if (pitchRange < _nodThreshold) return false;

    // 检测到完整的点头动作（变化幅度足够大）
    return pitchRange > _nodThreshold * 1.5;
  }

  /// 检测摇头动作
  /// 摇头：yaw 先增大（向右）再减小（向左），或反之
  bool _detectShakeAction(List<HeadPoseData> poses) {
    if (poses.length < 5) return false;

    // 提取 yaw 值
    final yawValues = poses.map((p) => p.yaw).toList();

    // 计算最大最小值
    final minYaw = yawValues.reduce(math.min);
    final maxYaw = yawValues.reduce(math.max);
    final yawRange = maxYaw - minYaw;

    // 角度变化超过阈值
    if (yawRange < _shakeThreshold) return false;

    // 检测到完整的摇头动作
    return yawRange > _shakeThreshold * 1.5;
  }

  /// 动作检测成功回调
  Future<void> _onActionDetected(LivenessActionType actionType) async {
    // 防重复触发
    if (_isActionDetected) return;
    _isActionDetected = true;

    _setState(LivenessState.actionDetected);
    _notifyMessage('已检测到${actionType.label}动作');

    // 停止检测（停止图像流和定时拍照）
    await stopLivenessDetection();

    // 捕获一张最终照片作为记录
    await _captureImageForRecord();

    // 设置成功状态
    _setState(LivenessState.success);
    _notifyMessage('活体检测成功');

    // 返回结果
    final result = LivenessResult.success(
      actionType: actionType,
      capturedImagePaths: _capturedImages,
      videoPath: _recordedVideoPath,
    );

    debugPrint('活体检测成功: ${result.message}');
    debugPrint('捕获图片: ${_capturedImages.length} 张');
    debugPrint('视频路径: $_recordedVideoPath');

    // 通过回调返回结果
    _onLivenessSuccess?.call(result);
  }

  /// 捕获图片用于记录（带防并发锁）
  Future<void> _captureImageForRecord() async {
    // 防并发：前一张 takePicture 未完成则跳过
    if (_isCapturing) return;
    _isCapturing = true;

    try {
      if (_cameraController == null || !_cameraController!.value.isInitialized) {
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final imagePath =
          '${tempDir.path}/liveness_face_$timestamp.jpg';

      final XFile image = await _cameraController!.takePicture();
      await image.saveTo(imagePath);

      _capturedImages.add(imagePath);
      onImageCaptured?.call(XFile(imagePath));

      debugPrint('捕获活体检测图片: $imagePath');
    } catch (e) {
      debugPrint('捕获图片失败: $e');
    } finally {
      _isCapturing = false;
    }
  }

  /// 设置状态并通知
  void _setState(LivenessState state) {
    _currentState = state;
    onStateChanged?.call(state);
  }

  /// 通知消息
  void _notifyMessage(String message) {
    debugPrint('[Liveness] $message');
    onMessage?.call(message);
  }

  /// 释放资源
  Future<void> dispose() async {
    _isDetecting = false;
    _isActionDetected = false;
    _isCapturing = false;
    _detectionTimer?.cancel();
    _timeoutTimer?.cancel();
    _captureTimer?.cancel();
    _captureTimer = null;

    if (_isStreaming) {
      _isStreaming = false;
      try {
        await _cameraController?.stopImageStream();
      } catch (_) {}
    }

    try {
      if (_cameraController?.value.isRecordingVideo == true) {
        await _cameraController?.stopVideoRecording();
      }
    } catch (_) {}

    // 注意：不再 dispose CameraController，因为 register_form.dart 中的共享控制器会统一清理
    _cameraController = null;

    try {
      _faceDetector?.close();
    } catch (_) {}
    _faceDetector = null;

    _isInitialized = false;
    _poseHistory.clear();
    _capturedImages.clear();
    _recordedVideoPath = null;

    debugPrint('FaceLivenessService 已释放');
  }
}
