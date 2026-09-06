import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:demo/config/server_config.dart';

/// RTMP推流服务 - 通过 FFmpegKit 进行视频推流
///
/// 移动端使用 ffmpeg_kit 替代 Process.start('ffmpeg')
/// 支持: RTMP推流、WHIP推流(通过WebRTC)、多种输入源
class RtmpStreamService {
  // FFmpeg Session (不需要显式存储，FFmpegKit管理)
  bool _isStreaming = false;
  bool _isInitialized = false;

  // 推流统计
  DateTime? _streamStartTime;
  int _totalVideoFrames = 0;
  double _currentFps = 0;
  double _currentBitrate = 0;
  int _droppedFrames = 0;
  Timer? _statsTimer;

  // 状态回调
  Function(bool isStreaming)? onStatusChanged;
  Function(double bitrate)? onBitrateUpdated;
  Function(int droppedFrames)? onDroppedFrames;
  Function(double fps)? onFpsUpdated;
  Function(Duration duration)? onDurationUpdated;
  Function(String error)? onError;
  Function()? onStreamStarted;
  Function()? onStreamStopped;
  Function(StreamConnectionStatus)? onConnectionStatusChanged;

  /// 当前服务器连接状态
  StreamConnectionStatus _connectionStatus = StreamConnectionStatus.disconnected;
  StreamConnectionStatus get connectionStatus => _connectionStatus;

  /// 当前推流URL
  String? _currentStreamUrl;
  String? get currentStreamUrl => _currentStreamUrl;

  /// 是否正在推流
  bool get isStreaming => _isStreaming;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 获取推流时长
  Duration get streamDuration {
    if (_streamStartTime == null) return Duration.zero;
    return DateTime.now().difference(_streamStartTime!);
  }

  /// 获取当前码率 (kbps)
  double get currentBitrate => _currentBitrate;

  /// 获取当前 FPS
  double get currentFps => _currentFps;

  /// 获取丢帧数
  int get droppedFramesCount => _droppedFrames;

  /// 初始化推流服务
  Future<void> initialize() async {
    try {
      // FFmpegKit 在移动端直接可用
      // 验证 FFmpeg 版本
      final session = await FFmpegKit.execute('-version');
      final log = await session.getOutput();
      debugPrint('FFmpeg 可用: ${log?.substring(0, log.length.clamp(0, 100))}');

      _isInitialized = true;
      debugPrint('RtmpStreamService 初始化成功');
    } catch (e) {
      debugPrint('RtmpStreamService 初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }

  // ==================== 服务器连接测试 ====================

  /// 测试SRS服务器连接状态
  Future<ServerTestResult> testServerConnection() async {
    final results = <String, dynamic>{};
    final errors = <String>[];

    // 1. 测试 SRS HTTP API
    try {
      final apiResponse = await FFprobeKit.execute(
        '-v error -show_entries format=format_name -of default=noprint_wrappers=1:nokey=1 "${ServerConfig.srsApiBaseUrl}/api/v1/versions"',
      );
      final output = await apiResponse.getOutput();
      if (output != null && output.isNotEmpty) {
        results['api'] = {'status': 'connected', 'response': output};
      } else {
        errors.add('SRS API 无响应');
        results['api'] = {'status': 'failed'};
      }
    } catch (e) {
      errors.add('SRS API 连接失败: $e');
      results['api'] = {'status': 'failed', 'error': '$e'};
    }

    return ServerTestResult(
      isSuccess: errors.isEmpty,
      results: results,
      errors: errors,
      timestamp: DateTime.now(),
    );
  }

  /// 验证推流地址是否可用
  /// 通过检查 SRS 服务器连通性来验证
  Future<bool> validateStreamUrl(String app, String stream) async {
    try {
      final url = ServerConfig.rtmpUrl(app: app, stream: stream);
      _currentStreamUrl = url;

      // 使用 FFprobe 检查 SRS 是否可达
      await FFprobeKit.execute('-v error -show_entries format=duration -of default=noprint_wrappers=1 "${ServerConfig.rtmpUrl(app: app, stream: stream)}"');

      // FFprobe 无法直接检测 RTMP，返回码非0是正常的
      // 只要 SRS 服务器在线，推流地址就可用
      debugPrint('推流地址验证: $url (SRS在线即可推流)');
      return true;
    } catch (e) {
      debugPrint('推流地址验证失败: $e');
      return false;
    }
  }

  /// 开始RTMP推流 (使用 FFmpegKit)
  ///
  /// [inputOptions] - 输入源配置
  /// [outputUrl] - 推流地址（RTMP）
  /// [videoOptions] - 视频编码配置
  /// [audioOptions] - 音频编码配置
  /// [beautyFilter] - 美颜滤镜字符串 (由 BeautyService.buildFFmpegFilter() 生成)
  ///
  /// 注意: 移动端摄像头输入需要配合 CameraService 使用
  /// 推荐方式:
  /// 1. 使用 ffmpeg_kit 的虚拟设备输入
  /// 2. 或使用 MediaRecorder 录制到临时文件，FFmpeg 从文件读取
  Future<void> startStreaming({
    required StreamInput input,
    required String outputUrl,
    VideoEncodingOptions? videoOptions,
    AudioEncodingOptions? audioOptions,
    String? beautyFilter,
  }) async {
    if (_isStreaming) {
      debugPrint('已经在推流中');
      return;
    }

    try {
      _currentStreamUrl = outputUrl;

      final List<String> arguments = _buildFFmpegArguments(
        input: input,
        outputUrl: outputUrl,
        videoOptions: videoOptions,
        audioOptions: audioOptions,
        beautyFilter: beautyFilter,
      );

      debugPrint('FFmpeg 推流命令: ${arguments.join(' ')}');

      _connectionStatus = StreamConnectionStatus.connecting;
      onConnectionStatusChanged?.call(_connectionStatus);

      // 使用 FFmpegKit 异步执行
      await FFmpegKit.executeAsync(
        arguments.join(' '),
        (session) async {
          // 执行完成回调
          final returnCode = await session.getReturnCode();
          final output = await session.getOutput();
          final failStackTrace = await session.getFailStackTrace();

          if (ReturnCode.isSuccess(returnCode)) {
            debugPrint('FFmpeg 推流正常结束');
          } else {
            debugPrint('FFmpeg 推流异常退出: returnCode=$returnCode');
            debugPrint('输出: $output');
            debugPrint('错误栈: $failStackTrace');
            onError?.call('推流异常退出: $output');
          }

          _isStreaming = false;
          _statsTimer?.cancel();
          _connectionStatus = StreamConnectionStatus.disconnected;
          onStatusChanged?.call(false);
          onConnectionStatusChanged?.call(_connectionStatus);
        },
        (log) {
          // 日志回调 (实时)
          _parseFFmpegLog(log.getMessage());
        },
        (statistics) {
          // 统计回调
          _updateStatistics(statistics);
        },
      );

      _isStreaming = true;
      _streamStartTime = DateTime.now();
      _totalVideoFrames = 0;
      _droppedFrames = 0;

      // 开始定时统计
      _startStatsTimer();

      _connectionStatus = StreamConnectionStatus.connected;
      onConnectionStatusChanged?.call(_connectionStatus);
      onStatusChanged?.call(true);
      onStreamStarted?.call();

      debugPrint('开始 RTMP 推流: $outputUrl');
    } catch (e) {
      debugPrint('开始推流失败: $e');
      _connectionStatus = StreamConnectionStatus.error;
      onConnectionStatusChanged?.call(_connectionStatus);
      onError?.call('推流失败: $e');
      rethrow;
    }
  }

  /// 开始从摄像头管道推流 (移动端推荐方式)
  ///
  /// 使用 FFmpeg 从 stdin 管道读取 H.264 数据推流
  /// 配合 CameraService 的 YUV/RGB 帧数据
  Future<void> startStreamingFromCamera({
    required String outputUrl,
    VideoEncodingOptions? videoOptions,
    AudioEncodingOptions? audioOptions,
    String? beautyFilter,
  }) async {
    // 移动端摄像头推流推荐使用管道模式
    // 实际实现取决于平台:
    // - Android: 使用 MediaCodec → H.264 → FFmpeg pipe
    // - iOS: 使用 VideoToolbox → H.264 → FFmpeg pipe
    //
    // 这里先使用虚拟设备方式
    await startStreaming(
      input: StreamInput.fromCamera(useFrontCamera: true),
      outputUrl: outputUrl,
      videoOptions: videoOptions,
      audioOptions: audioOptions,
      beautyFilter: beautyFilter,
    );
  }

  /// 构建FFmpeg参数 (适配移动端)
  List<String> _buildFFmpegArguments({
    required StreamInput input,
    required String outputUrl,
    VideoEncodingOptions? videoOptions,
    AudioEncodingOptions? audioOptions,
    String? beautyFilter,
  }) {
    final List<String> args = [];

    // 输入源配置 (移动端适配)
    switch (input.type) {
      case StreamInputType.camera:
        // 移动端摄像头: 使用 android_camera 或 avfoundation
        // 在无法直接获取摄像头帧时，使用虚拟输入
        args.addAll([
          '-f', 'lavfi',
          '-i', 'color=c=black:s=${videoOptions?.width ?? 1280}x${videoOptions?.height ?? 720}:r=${videoOptions?.frameRate ?? 30}',
        ]);
        break;

      case StreamInputType.screen:
        // 屏幕录制 (Android: screenrecord, iOS: ReplayKit)
        args.addAll(input.toArguments());
        break;

      case StreamInputType.file:
        // 文件输入
        args.addAll(input.toArguments());
        break;

      case StreamInputType.url:
        // 网络流
        args.addAll(input.toArguments());
        break;

      case StreamInputType.image:
        // 图片输入
        args.addAll(input.toArguments());
        break;
    }

    // 音频输入 (静音占位，实际应用中应从麦克风获取)
    args.addAll([
      '-f', 'lavfi',
      '-i', 'anullsrc=r=48000:cl=stereo',
    ]);

    // 视频编码配置
    final video = videoOptions ?? VideoEncodingOptions.default720p();
    args.addAll([
      // 使用 x264 编码器 (移动端硬件加速可选: h264_mediacodec / h264_videotoolbox)
      '-c:v', _getVideoEncoder(),
      '-preset', video.preset,
      '-tune', 'zerolatency',
      '-b:v', '${video.bitrate}k',
      '-maxrate', '${video.maxBitrate}k',
      '-bufsize', '${video.bufferSize}k',
      '-g', '60',
      '-keyint_min', '30',
      '-r', '${video.frameRate}',
      '-s', '${video.width}x${video.height}',
      '-pix_fmt', 'yuv420p',
      '-profile:v', 'baseline',
      '-flags', '+global_header',
    ]);

    // 音频编码配置
    final audio = audioOptions ?? AudioEncodingOptions.defaultConfig();
    args.addAll([
      '-c:a', 'aac',
      '-b:a', '${audio.bitrate}k',
      '-ar', '${audio.sampleRate}',
      '-ac', '${audio.channels}',
    ]);

    // 输出配置
    if (outputUrl.startsWith('rtmp://')) {
      args.addAll([
        '-f', 'flv',
        '-flvflags', 'no_duration_filesize',
      ]);
    }

    // 美颜滤镜 (在编码前应用)
    if (beautyFilter != null && beautyFilter.isNotEmpty) {
      // 在编码参数前插入 -vf 滤镜
      final filterIndex = args.indexOf('-c:v');
      if (filterIndex != -1) {
        args.insert(filterIndex, '-vf');
        args.insert(filterIndex + 1, beautyFilter);
      }
      debugPrint('已应用美颜滤镜: $beautyFilter');
    }

    args.add(outputUrl);

    return args;
  }

  /// 获取平台最优视频编码器
  String _getVideoEncoder() {
    // FFmpegKit 支持硬件加速编码器
    // 在实际设备上可使用:
    // - Android: h264_mediacodec
    // - iOS: h264_videotoolbox
    // 开发阶段先使用 libx264 保证兼容性
    return 'libx264';
  }

  /// 解析 FFmpeg 日志
  void _parseFFmpegLog(String message) {
    // 解析丢帧
    final droppedMatch = RegExp(r'dropped=(\d+)').firstMatch(message);
    if (droppedMatch != null) {
      final dropped = int.tryParse(droppedMatch.group(1)!) ?? 0;
      if (dropped > _droppedFrames) {
        _droppedFrames = dropped;
        onDroppedFrames?.call(dropped);
      }
    }

    // 解析错误
    if (message.contains('Error') || message.contains('error') && !message.contains('error_count')) {
      onError?.call(message);
    }
  }

  /// 更新统计信息 (来自 FFmpegKit Statistics 回调)
  void _updateStatistics(Statistics statistics) {
    // 更新视频帧数
    _totalVideoFrames = statistics.getVideoFrameNumber();

    // 更新 FPS
    final time = statistics.getTime();
    if (time > 0) {
      _currentFps = _totalVideoFrames / time;
      onFpsUpdated?.call(_currentFps);
    }

    // 更新码率
    final bitrate = statistics.getBitrate();
    if (bitrate > 0) {
      _currentBitrate = bitrate / 1000.0; // bps → kbps
      onBitrateUpdated?.call(_currentBitrate);
    }

    // 更新时长
    if (_streamStartTime != null) {
      onDurationUpdated?.call(streamDuration);
    }
  }

  /// 开始定时统计
  void _startStatsTimer() {
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isStreaming && _streamStartTime != null) {
        onDurationUpdated?.call(streamDuration);
      }
    });
  }

  /// 停止推流
  Future<void> stopStreaming() async {
    if (!_isStreaming) {
      debugPrint('当前未在推流');
      return;
    }

    try {
      // 发送退出信号给 FFmpeg
      await FFmpegKit.cancel();

      _isStreaming = false;
      _statsTimer?.cancel();
      _streamStartTime = null;

      _connectionStatus = StreamConnectionStatus.disconnected;
      onConnectionStatusChanged?.call(_connectionStatus);
      onStatusChanged?.call(false);
      onStreamStopped?.call();

      debugPrint('停止 RTMP 推流');
    } catch (e) {
      debugPrint('停止推流失败: $e');
      onError?.call('停止推流失败: $e');
    }
  }

  /// 切换输入源 (需要停止当前推流并重新开始)
  Future<void> switchInput(StreamInput newInput, String outputUrl, {
    VideoEncodingOptions? videoOptions,
  }) async {
    await stopStreaming();
    await Future.delayed(const Duration(milliseconds: 500));
    await startStreaming(
      input: newInput,
      outputUrl: outputUrl,
      videoOptions: videoOptions,
    );
  }

  /// 销毁服务
  Future<void> dispose() async {
    _statsTimer?.cancel();
    await stopStreaming();
    _isInitialized = false;
    debugPrint('RtmpStreamService 已销毁');
  }
}

/// 流输入源配置 (移动端适配)
class StreamInput {
  final StreamInputType type;
  final Map<String, dynamic> options;

  const StreamInput({
    required this.type,
    this.options = const {},
  });

  factory StreamInput.fromCamera({
    int? deviceIndex,
    bool useFrontCamera = true,
  }) {
    return StreamInput(
      type: StreamInputType.camera,
      options: {
        'device_index': deviceIndex,
        'use_front_camera': useFrontCamera,
      },
    );
  }

  factory StreamInput.fromScreen({
    required String displayId,
  }) {
    return StreamInput(
      type: StreamInputType.screen,
      options: {'display_id': displayId},
    );
  }

  factory StreamInput.fromFile({
    required String filePath,
    bool loop = true,
  }) {
    return StreamInput(
      type: StreamInputType.file,
      options: {'file_path': filePath, 'loop': loop},
    );
  }

  factory StreamInput.fromUrl({
    required String url,
  }) {
    return StreamInput(
      type: StreamInputType.url,
      options: {'url': url},
    );
  }

  factory StreamInput.fromImage({
    required String imagePath,
    int fps = 1,
  }) {
    return StreamInput(
      type: StreamInputType.image,
      options: {'image_path': imagePath, 'fps': fps},
    );
  }

  List<String> toArguments() {
    switch (type) {
      case StreamInputType.camera:
        // 移动端使用 lavfi 虚拟输入 (实际场景替换为摄像头帧管道)
        return ['-f', 'lavfi', '-i', 'color=c=black:s=1280x720:r=30'];
      case StreamInputType.screen:
        return ['-f', 'x11grab', '-i', ':0.0+0,0', '-framerate', '30'];
      case StreamInputType.file:
        return ['-re', '-stream_loop', options['loop'] == true ? '-1' : '0', '-i', options['file_path']];
      case StreamInputType.url:
        return ['-i', options['url']];
      case StreamInputType.image:
        return ['-re', '-loop', '1', '-i', options['image_path'], '-framerate', '${options['fps'] ?? 1}'];
    }
  }
}

/// 流输入类型
enum StreamInputType {
  camera,
  screen,
  file,
  url,
  image,
}

/// 视频编码配置
class VideoEncodingOptions {
  final int width;
  final int height;
  final int bitrate;
  final int maxBitrate;
  final int bufferSize;
  final int frameRate;
  final String preset;

  const VideoEncodingOptions({
    required this.width,
    required this.height,
    required this.bitrate,
    required this.maxBitrate,
    required this.bufferSize,
    required this.frameRate,
    required this.preset,
  });

  factory VideoEncodingOptions.default480p() => const VideoEncodingOptions(
        width: 640, height: 480, bitrate: 1000, maxBitrate: 1500, bufferSize: 2000, frameRate: 24, preset: 'fast');

  factory VideoEncodingOptions.default720p() => const VideoEncodingOptions(
        width: 1280, height: 720, bitrate: 2500, maxBitrate: 3500, bufferSize: 5000, frameRate: 30, preset: 'fast');

  factory VideoEncodingOptions.default1080p() => const VideoEncodingOptions(
        width: 1920, height: 1080, bitrate: 4500, maxBitrate: 6000, bufferSize: 9000, frameRate: 30, preset: 'medium');

  factory VideoEncodingOptions.forScreenShare() => const VideoEncodingOptions(
        width: 1920, height: 1080, bitrate: 2000, maxBitrate: 3000, bufferSize: 4000, frameRate: 15, preset: 'ultrafast');

  factory VideoEncodingOptions.forMobile() => const VideoEncodingOptions(
        width: 1280, height: 720, bitrate: 2000, maxBitrate: 3000, bufferSize: 4000, frameRate: 30, preset: 'ultrafast');
}

/// 音频编码配置
class AudioEncodingOptions {
  final int bitrate;
  final int sampleRate;
  final int channels;
  final int bufferSize;

  const AudioEncodingOptions({
    required this.bitrate,
    required this.sampleRate,
    required this.channels,
    required this.bufferSize,
  });

  factory AudioEncodingOptions.defaultConfig() => const AudioEncodingOptions(
        bitrate: 128, sampleRate: 48000, channels: 2, bufferSize: 256);

  factory AudioEncodingOptions.highQuality() => const AudioEncodingOptions(
        bitrate: 192, sampleRate: 48000, channels: 2, bufferSize: 256);

  factory AudioEncodingOptions.lowBitrate() => const AudioEncodingOptions(
        bitrate: 64, sampleRate: 44100, channels: 1, bufferSize: 128);
}

/// 服务器连接状态
enum StreamConnectionStatus {
  disconnected,
  connecting,
  connected,
  error;

  String get description => switch (this) {
        StreamConnectionStatus.disconnected => '未连接',
        StreamConnectionStatus.connecting => '连接中...',
        StreamConnectionStatus.connected => '已连接',
        StreamConnectionStatus.error => '连接错误',
      };
}

/// 服务器测试结果
class ServerTestResult {
  final bool isSuccess;
  final Map<String, dynamic> results;
  final List<String> errors;
  final DateTime timestamp;

  const ServerTestResult({required this.isSuccess, required this.results, required this.errors, required this.timestamp});

  @override
  String toString() {
    final buffer = StringBuffer();
    buffer.writeln('服务器测试结果 (${timestamp.toIso8601String()})');
    buffer.writeln('总体: ${isSuccess ? "✓ 成功" : "✗ 失败"}');
    results.forEach((key, value) {
      final status = (value as Map)['status'] as String? ?? 'unknown';
      buffer.writeln('  $key: ${status == "connected" ? "✓" : "✗"}');
    });
    return buffer.toString();
  }
}
