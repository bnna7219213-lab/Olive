import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;

/// 文件上传结果
class FileUploadResult {
  final bool success;
  final String? fileUrl;
  final String? fileName;
  final String? objectName;
  final String? error;

  FileUploadResult({
    required this.success,
    this.fileUrl,
    this.fileName,
    this.objectName,
    this.error,
  });

  factory FileUploadResult.success({
    required String fileUrl,
    required String fileName,
    String? objectName,
  }) {
    return FileUploadResult(
      success: true,
      fileUrl: fileUrl,
      fileName: fileName,
      objectName: objectName,
    );
  }

  factory FileUploadResult.failure(String error) {
    return FileUploadResult(
      success: false,
      error: error,
    );
  }
}

/// 文件上传服务
/// 用于上传人脸检测相关的图片和视频到后台服务器
class FileUploadService {
  final Dio _dio;

  /// 构造函数
  /// [baseUrl] 后端API基础地址，例如 'http://your-api.com'
  /// [token] 可选的认证token
  FileUploadService({
    required String baseUrl,
    String? token,
  }) : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 60),
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )) {
    // 添加日志拦截器（调试模式）
    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(
        requestBody: true,
        responseBody: true,
        logPrint: (log) => debugPrint('[FileUpload] $log'),
      ));
    }
  }

  /// 上传图片
  /// [imagePath] 图片文件路径
  /// [onProgress] 上传进度回调 (0.0 - 1.0)
  /// 返回上传结果
  Future<FileUploadResult> uploadImage({
    required String imagePath,
    Function(double progress)? onProgress,
  }) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        return FileUploadResult.failure('文件不存在: $imagePath');
      }

      // 验证文件类型
      final ext = path.extension(imagePath).toLowerCase();
      if (!['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'].contains(ext)) {
        return FileUploadResult.failure('不支持的图片格式: $ext');
      }

      // 验证文件大小 (5MB)
      final fileSize = await file.length();
      if (fileSize > 5 * 1024 * 1024) {
        return FileUploadResult.failure('图片大小不能超过5MB');
      }

      // 创建FormData
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          imagePath,
          filename: path.basename(imagePath),
        ),
      });

      // 发送请求
      final response = await _dio.post(
        '/api/files/upload/image',
        data: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call(sent / total);
          }
        },
      );

      // 解析响应
      if (response.statusCode == 200 && response.data['code'] == 200) {
        final data = response.data['data'];
        return FileUploadResult.success(
          fileUrl: data['url'] ?? '',
          fileName: path.basename(imagePath),
          objectName: data['objectName'],
        );
      } else {
        return FileUploadResult.failure(
          response.data['message'] ?? '上传失败',
        );
      }
    } on DioException catch (e) {
      debugPrint('上传图片失败: ${e.message}');
      return FileUploadResult.failure(
        e.response?.data?['message'] ?? e.message ?? '网络错误',
      );
    } catch (e) {
      debugPrint('上传图片失败: $e');
      return FileUploadResult.failure(e.toString());
    }
  }

  /// 批量上传图片
  /// [imagePaths] 图片文件路径列表
  /// [onProgress] 总体上传进度回调 (0.0 - 1.0)
  /// [onEachComplete] 每张图片上传完成回调
  Future<List<FileUploadResult>> uploadImages({
    required List<String> imagePaths,
    Function(double progress)? onProgress,
    Function(FileUploadResult result, int index)? onEachComplete,
  }) async {
    final results = <FileUploadResult>[];
    int completed = 0;

    for (int i = 0; i < imagePaths.length; i++) {
      final result = await uploadImage(
        imagePath: imagePaths[i],
        onProgress: (progress) {
          // 单张图片进度映射到总体进度
          final totalProgress = (completed + progress) / imagePaths.length;
          onProgress?.call(totalProgress);
        },
      );

      results.add(result);
      completed++;
      onEachComplete?.call(result, i);

      // 更新总体进度
      onProgress?.call(completed / imagePaths.length);
    }

    return results;
  }

  /// 上传视频
  /// [videoPath] 视频文件路径
  /// [onProgress] 上传进度回调 (0.0 - 1.0)
  /// 返回上传结果
  Future<FileUploadResult> uploadVideo({
    required String videoPath,
    Function(double progress)? onProgress,
  }) async {
    try {
      final file = File(videoPath);
      if (!await file.exists()) {
        return FileUploadResult.failure('文件不存在: $videoPath');
      }

      // 验证文件类型
      final ext = path.extension(videoPath).toLowerCase();
      if (!['.mp4', '.mov', '.avi', '.mkv', '.webm', '.flv'].contains(ext)) {
        return FileUploadResult.failure('不支持的视频格式: $ext');
      }

      // 验证文件大小 (100MB)
      final fileSize = await file.length();
      if (fileSize > 100 * 1024 * 1024) {
        return FileUploadResult.failure('视频大小不能超过100MB');
      }

      // 创建FormData
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          videoPath,
          filename: path.basename(videoPath),
        ),
      });

      // 发送请求
      final response = await _dio.post(
        '/api/files/upload/video',
        data: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call(sent / total);
          }
        },
      );

      // 解析响应
      if (response.statusCode == 200 && response.data['code'] == 200) {
        final data = response.data['data'];
        return FileUploadResult.success(
          fileUrl: data['url'] ?? '',
          fileName: path.basename(videoPath),
          objectName: data['objectName'],
        );
      } else {
        return FileUploadResult.failure(
          response.data['message'] ?? '上传失败',
        );
      }
    } on DioException catch (e) {
      debugPrint('上传视频失败: ${e.message}');
      // 如果接口不存在，尝试使用通用上传接口
      if (e.response?.statusCode == 404) {
        debugPrint('视频上传接口不存在，尝试使用通用上传...');
        return _uploadToGenericEndpoint(videoPath, 'video', onProgress);
      }
      return FileUploadResult.failure(
        e.response?.data?['message'] ?? e.message ?? '网络错误',
      );
    } catch (e) {
      debugPrint('上传视频失败: $e');
      return FileUploadResult.failure(e.toString());
    }
  }

  /// 使用通用上传接口
  Future<FileUploadResult> _uploadToGenericEndpoint(
    String filePath,
    String type,
    Function(double progress)? onProgress,
  ) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          filename: path.basename(filePath),
        ),
        'type': type,
      });

      final response = await _dio.post(
        '/api/upload',
        data: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call(sent / total);
          }
        },
      );

      if (response.statusCode == 200) {
        final data = response.data['data'] ?? response.data;
        return FileUploadResult.success(
          fileUrl: data['url'] ?? data['fileUrl'] ?? '',
          fileName: path.basename(filePath),
        );
      } else {
        return FileUploadResult.failure('上传失败');
      }
    } catch (e) {
      return FileUploadResult.failure(e.toString());
    }
  }

  /// 上传活体检测记录（图片+视频）
  /// [imagePaths] 检测到的人脸图片路径列表
  /// [videoPath] 录制的视频路径（可选）
  /// [livenessType] 活体检测类型（'shake_head' 或 'nod_head'）
  /// [onProgress] 总体上传进度回调 (0.0 - 1.0)
  /// 返回上传结果字典：{'images': [...], 'video': result}
  Future<Map<String, dynamic>> uploadLivenessRecord({
    required List<String> imagePaths,
    String? videoPath,
    required String livenessType,
    Function(double progress)? onProgress,
  }) async {
    final results = <String, dynamic>{
      'images': <FileUploadResult>[],
      'video': null,
      'success': false,
    };

    try {
      // 上传图片
      if (imagePaths.isNotEmpty) {
        final imageResults = await uploadImages(
          imagePaths: imagePaths,
          onProgress: (progress) {
            // 如果有视频，图片上传占70%进度
            final baseProgress = videoPath != null ? progress * 0.7 : progress;
            onProgress?.call(baseProgress);
          },
        );
        results['images'] = imageResults;
      }

      // 上传视频
      if (videoPath != null) {
        final videoResult = await uploadVideo(
          videoPath: videoPath,
          onProgress: (progress) {
            // 视频上传占30%进度（如果有图片的话）
            final baseProgress = imagePaths.isNotEmpty
                ? 0.7 + progress * 0.3
                : progress;
            onProgress?.call(baseProgress);
          },
        );
        results['video'] = videoResult;
      }

      // 判断是否全部成功
      final allImagesSuccess = results['images'].every((r) => r.success);
      final videoSuccess = results['video'] == null || results['video'].success;
      results['success'] = allImagesSuccess && videoSuccess;

      return results;
    } catch (e) {
      debugPrint('上传活体检测记录失败: $e');
      results['error'] = e.toString();
      return results;
    }
  }

  /// 更新认证Token
  void updateToken(String? token) {
    if (token != null) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    } else {
      _dio.options.headers.remove('Authorization');
    }
  }

  /// 释放资源
  void dispose() {
    _dio.close();
  }
}

// 扩展日志打印函数由 Dio LogInterceptor 内部使用
// void _printLog(Object object) {
//   debugPrint(object.toString());
// }
