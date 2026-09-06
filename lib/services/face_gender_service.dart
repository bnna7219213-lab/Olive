import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// 检测到的性别结果
enum DetectedGender {
  male('MALE', '男'),
  female('FEMALE', '女');

  final String value;
  final String label;
  const DetectedGender(this.value, this.label);
}

/// 人脸性别识别服务
class FaceGenderService {
  CameraController? _cameraController;
  FaceDetector? _faceDetector;
  List<CameraDescription> _cameras = [];
  bool _isInitialized = false;
  bool _isProcessing = false;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 当前摄像头控制器
  CameraController? get cameraController => _cameraController;

  /// 是否正在处理
  bool get isProcessing => _isProcessing;

  /// 隐私提示文案
  static const String privacyNotice =
      '不会将你的人脸识别图片上传记录，识别完成便会清除';

  /// 初始化前置摄像头
  /// 可传入已有的 CameraController 共享使用（避免多 CameraController 冲突）
  Future<void> initialize({CameraController? controller}) async {
    if (_isInitialized) return;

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

        // 初始化摄像头控制器
        _cameraController = CameraController(
          frontCamera,
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.nv21,
        );

        await _cameraController!.initialize();
      }

      // 初始化人脸检测器
      final options = FaceDetectorOptions(
        enableLandmarks: true,
        enableContours: false,
        enableClassification: true,
        enableTracking: false,
        performanceMode: FaceDetectorMode.fast,
      );
      _faceDetector = FaceDetector(options: options);

      _isInitialized = true;
      debugPrint('FaceGenderService 初始化成功');
    } catch (e) {
      debugPrint('FaceGenderService 初始化失败: $e');
      await dispose();
      rethrow;
    }
  }

  /// 启动摄像头预览（CameraPreview widget 会自动渲染，无需手动 startImageStream）
  /// startImageStream 由活体检测服务在需要时调用，避免冲突
  Future<void> startPreview() async {
    if (_cameraController == null || !_isInitialized) {
      throw Exception('服务未初始化');
    }

    if (!_cameraController!.value.isInitialized) {
      await _cameraController!.initialize();
    }

    // CameraPreview widget 会自动渲染摄像头画面，无需在此调用 startImageStream
    debugPrint('FaceGenderService 预览已就绪');
  }

  /// 停止摄像头预览
  Future<void> stopPreview() async {
    if (_cameraController == null) return;

    try {
      await _cameraController!.stopImageStream();
    } catch (e) {
      debugPrint('停止摄像头预览失败: $e');
    }
  }

  /// 摄像头帧回调
  void _onCameraFrame(CameraImage image) {
    // 已经在处理中，跳过
    if (_isProcessing) return;
    // 这里可以添加实时检测逻辑
    // 目前主要用于拍照检测
  }

  /// 检测人脸并识别性别（拍照方式）
  /// 返回检测到的性别，失败返回 null
  Future<DetectedGender?> detectGenderFromFrame() async {
    if (_cameraController == null || !_isInitialized) {
      throw Exception('服务未初始化');
    }

    if (_isProcessing) {
      return null;
    }

    _isProcessing = true;

    try {
      // 拍照获取当前帧（带重试，应对 takePicture 并发冲突）
      XFile imageFile;
      int retryCount = 0;
      const maxRetries = 3;
      while (true) {
        try {
          imageFile = await _cameraController!.takePicture();
          break;
        } on CameraException catch (e) {
          if (e.code == 'Previous capture has not returned yet.' &&
              retryCount < maxRetries) {
            retryCount++;
            debugPrint('拍照冲突，等待300ms后重试 ($retryCount/$maxRetries)');
            await Future.delayed(const Duration(milliseconds: 300));
          } else {
            rethrow;
          }
        }
      }

      final inputImage = InputImage.fromFilePath(imageFile.path);

      // 人脸检测 - 正确方法名是 processImage
      final faces = await _faceDetector!.processImage(inputImage);

      if (faces.isEmpty) {
        debugPrint('未检测到人脸');
        return null;
      }

      // 取第一张人脸进行性别估算
      final face = faces.first;

      // 基于人脸特征估算性别
      final gender = _estimateGender(face);

      debugPrint('检测到性别: ${gender?.label ?? "未知"}');

      return gender;
    } catch (e) {
      debugPrint('性别检测失败: $e');
      return null;
    } finally {
      _isProcessing = false;
    }
  }

  /// 基于人脸特征估算性别
  /// 注意：ML Kit 本身不提供性别分类，这里使用面部几何特征进行估算
  /// 这是一个简化的算法，实际项目中应使用专门的性别分类模型
  DetectedGender? _estimateGender(Face face) {
    // 获取面部边界框
    final boundingBox = face.boundingBox;

    // 计算面部宽高比
    final faceWidth = boundingBox.width.toDouble();
    final faceHeight = boundingBox.height.toDouble();
    final widthToHeightRatio = faceWidth / faceHeight;

    // 获取眼睛位置用于计算眼睛间距
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];

    double? eyeDistanceRatio;
    if (leftEye != null && rightEye != null) {
      final leftPos = leftEye.position;
      final rightPos = rightEye.position;
      final eyeDistance = _distance(
        leftPos.x.toDouble(),
        leftPos.y.toDouble(),
        rightPos.x.toDouble(),
        rightPos.y.toDouble(),
      );
      eyeDistanceRatio = eyeDistance / faceWidth;
    }

    // 获取嘴巴位置（ML Kit 使用 bottomMouth/leftMouth/rightMouth）
    final bottomMouth = face.landmarks[FaceLandmarkType.bottomMouth];
    final noseBase = face.landmarks[FaceLandmarkType.noseBase];

    double? mouthToNoseRatio;
    if (bottomMouth != null && noseBase != null) {
      final mouthY = bottomMouth.position.y.toDouble();
      final noseY = noseBase.position.y.toDouble();
      final mouthToNose = (mouthY - noseY).abs();
      mouthToNoseRatio = mouthToNose / faceHeight;
    }

    // 基于多个特征进行综合判断
    int maleScore = 0;
    int femaleScore = 0;

    // 特征1: 面部宽高比
    if (widthToHeightRatio > 0.78) {
      maleScore += 2;
    } else if (widthToHeightRatio < 0.72) {
      femaleScore += 2;
    } else {
      maleScore += 1;
      femaleScore += 1;
    }

    // 特征2: 眼睛间距与面部宽度比
    if (eyeDistanceRatio != null) {
      if (eyeDistanceRatio > 0.38) {
        femaleScore += 2;
      } else if (eyeDistanceRatio < 0.34) {
        maleScore += 2;
      }
    }

    // 特征3: 嘴巴到鼻子距离与面部高度比
    if (mouthToNoseRatio != null) {
      if (mouthToNoseRatio < 0.15) {
        femaleScore += 1;
      } else if (mouthToNoseRatio > 0.20) {
        maleScore += 1;
      }
    }

    // 根据总分判断性别
    debugPrint(
        '性别估算评分 - 男性: $maleScore, 女性: $femaleScore '
        '(宽高比: ${widthToHeightRatio.toStringAsFixed(2)}, '
        '眼距比: ${eyeDistanceRatio?.toStringAsFixed(2) ?? "N/A"}, '
        '嘴鼻比: ${mouthToNoseRatio?.toStringAsFixed(2) ?? "N/A"})');

    if (femaleScore > maleScore) {
      return DetectedGender.female;
    } else if (maleScore > femaleScore) {
      return DetectedGender.male;
    }

    // 平局时使用笑容概率作为辅助
    final smilingProb = face.smilingProbability ?? 0.5;
    if (smilingProb > 0.6) {
      // 统计上女性更易被检测为微笑，但这是非常弱的关联
      return DetectedGender.female;
    }

    return DetectedGender.male;
  }

  /// 计算两点之间的距离
  double _distance(double x1, double y1, double x2, double y2) {
    return math.sqrt(math.pow(x2 - x1, 2) + math.pow(y2 - y1, 2));
  }

  /// 释放资源
  Future<void> dispose() async {
    _isInitialized = false;
    _isProcessing = false;

    // 注意：不再 dispose CameraController，因为 register_form.dart 中的共享控制器会统一清理
    // 如果本服务拥有独立控制器（controller 参数为 null），才需要自行释放
    if (_cameraController != null) {
      try {
        await _cameraController!.stopImageStream();
      } catch (_) {}
    }
    _cameraController = null;

    try {
      _faceDetector?.close();
    } catch (_) {}
    _faceDetector = null;
  }
}
