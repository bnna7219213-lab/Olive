import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import 'package:demo/config/server_config.dart';

/// HLS播放器服务 - 用于观众端播放直播流 (CDN分发)
class HlsPlayerService {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isBuffering = false;

  // CDN配置
  String? _currentApp;
  String? _currentStream;
  bool _useLowLatency = false;

  // 播放状态回调
  Function(bool isPlaying)? onPlayingChanged;
  Function(bool isBuffering)? onBufferingChanged;
  Function(Duration position)? onPositionChanged;
  Function(Duration duration)? onDurationChanged;
  Function(VideoPlayerValue state)? onStateChanged;
  Function(String error)? onError;
  Function(bool isLive)? onLiveStatusChanged;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 是否正在播放
  bool get isPlaying => _isPlaying;

  /// 是否缓冲中
  bool get isBuffering => _isBuffering;

  /// 当前播放位置
  Duration get position => _controller?.value.position ?? Duration.zero;

  /// 视频总时长
  Duration get duration => _controller?.value.duration ?? Duration.zero;

  /// 视频播放控制器
  VideoPlayerController? get controller => _controller;

  /// 播放速率
  double get playbackSpeed => _controller?.value.playbackSpeed ?? 1.0;

  /// 音量 (0.0 - 1.0)
  double get volume => _controller?.value.volume ?? 1.0;
  
  /// 当前流信息
  String? get currentApp => _currentApp;
  String? get currentStream => _currentStream;
  
  /// 是否使用低延迟模式
  bool get useLowLatency => _useLowLatency;
  
  /// 是否为直播流
  bool get isLiveStream {
    if (_controller == null) return false;
    final duration = _controller!.value.duration;
    return duration == Duration.zero || duration.inHours > 10;
  }
  
  /// 获取HLS播放URL (使用ServerConfig)
  static String getHlsUrl({
    required String app,
    required String stream,
    bool lowLatency = false,
  }) {
    return ServerConfig.hlsUrl(app: app, stream: stream, lowLatency: lowLatency);
  }
  
  /// 获取FLV播放URL (使用ServerConfig)
  static String getFlvUrl({
    required String app,
    required String stream,
  }) {
    return ServerConfig.flvUrl(app: app, stream: stream);
  }

  /// 初始化HLS播放
  /// [hlsUrl] - HLS播放地址
  /// [autoPlay] - 是否自动播放
  Future<void> initialize({
    required String hlsUrl,
    bool autoPlay = true,
    bool lowLatency = false,
  }) async {
    try {
      // 清理旧的控制器
      await dispose();
      
      _useLowLatency = lowLatency;

      debugPrint('HLS播放器初始化: $hlsUrl (低延迟: $lowLatency)');

      // 创建HLS控制器
      _controller = VideoPlayerController.networkUrl(
        Uri.parse(hlsUrl),
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: false,
        ),
      );

      // 添加监听器
      _controller!.addListener(_onVideoPlayerStateChanged);

      // 初始化
      await _controller!.initialize();

      _isInitialized = true;

      // 触发时长回调
      onDurationChanged?.call(_controller!.value.duration);
      
      // 触发直播状态回调
      if (isLiveStream) {
        onLiveStatusChanged?.call(true);
      }

      // 自动播放
      if (autoPlay) {
        await play();
      }

      debugPrint('HLS播放器初始化成功');
    } catch (e) {
      debugPrint('HLS播放器初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }
  
  /// 使用app/stream初始化播放
  /// 便捷方法，自动使用ServerConfig配置
  Future<void> initializeWithStream({
    required String app,
    required String stream,
    bool autoPlay = true,
    bool lowLatency = true,
  }) async {
    _currentApp = app;
    _currentStream = stream;
    
    final hlsUrl = getHlsUrl(
      app: app,
      stream: stream,
      lowLatency: lowLatency,
    );
    
    await initialize(
      hlsUrl: hlsUrl,
      autoPlay: autoPlay,
      lowLatency: lowLatency,
    );
  }
  
  /// 切换低延迟模式
  Future<void> switchToLowLatency() async {
    if (_currentApp == null || _currentStream == null) return;
    if (_useLowLatency) return;
    
    await initializeWithStream(
      app: _currentApp!,
      stream: _currentStream!,
      autoPlay: _isPlaying,
      lowLatency: true,
    );
  }

  /// 监听器回调
  void _onVideoPlayerStateChanged() {
    if (_controller == null) return;

    final value = _controller!.value;
    final wasPlaying = _isPlaying;
    final wasBuffering = _isBuffering;

    _isPlaying = value.isPlaying;
    _isBuffering = value.isBuffering;

    // 播放状态变化
    if (wasPlaying != _isPlaying) {
      onPlayingChanged?.call(_isPlaying);
    }

    // 缓冲状态变化
    if (wasBuffering != _isBuffering) {
      onBufferingChanged?.call(_isBuffering);
    }

    // 位置更新
    onPositionChanged?.call(value.position);

    // 状态更新
    onStateChanged?.call(value);

    // 检查播放结束
    if (value.position >= value.duration && value.duration > Duration.zero) {
      debugPrint('HLS播放结束');
    }

    // 检查错误
    if (value.hasError) {
      debugPrint('HLS播放错误: ${value.errorDescription}');
      onError?.call(value.errorDescription ?? '未知错误');
    }
  }

  /// 开始播放
  Future<void> play() async {
    if (_controller == null || !_isInitialized) return;

    try {
      await _controller!.play();
      debugPrint('HLS开始播放');
    } catch (e) {
      debugPrint('播放失败: $e');
      onError?.call('播放失败: $e');
    }
  }

  /// 暂停播放
  Future<void> pause() async {
    if (_controller == null || !_isInitialized) return;

    try {
      await _controller!.pause();
      debugPrint('HLS暂停播放');
    } catch (e) {
      debugPrint('暂停失败: $e');
      onError?.call('暂停失败: $e');
    }
  }

  /// 停止播放
  Future<void> stop() async {
    if (_controller == null) return;

    try {
      await _controller!.pause();
      await _controller!.seekTo(Duration.zero);
      _isPlaying = false;
      onPlayingChanged?.call(false);
      debugPrint('HLS停止播放');
    } catch (e) {
      debugPrint('停止失败: $e');
    }
  }

  /// 跳转到指定位置
  Future<void> seekTo(Duration position) async {
    if (_controller == null || !_isInitialized) return;

    try {
      await _controller!.seekTo(position);
      debugPrint('HLS跳转至: $position');
    } catch (e) {
      debugPrint('跳转失败: $e');
    }
  }

  /// 跳转到直播当前位置(直播流)
  Future<void> seekToLive() async {
    if (_controller == null || !_isInitialized) return;

    try {
      // 获取当前可用的最大位置
      final maxPosition = _controller!.value.duration;
      if (maxPosition > Duration.zero) {
        await _controller!.seekTo(maxPosition);
        debugPrint('HLS跳转至直播位置');
      }
    } catch (e) {
      debugPrint('跳转直播位置失败: $e');
    }
  }

  /// 设置音量
  Future<void> setVolume(double volume) async {
    if (_controller == null) return;

    final clampedVolume = volume.clamp(0.0, 1.0);
    await _controller!.setVolume(clampedVolume);
    debugPrint('HLS音量设置: $clampedVolume');
  }

  /// 静音
  Future<void> mute() async {
    await setVolume(0.0);
  }

  /// 取消静音
  Future<void> unmute() async {
    await setVolume(1.0);
  }

  /// 设置播放速率
  Future<void> setPlaybackSpeed(double speed) async {
    if (_controller == null) return;

    final clampedSpeed = speed.clamp(0.25, 2.0);
    await _controller!.setPlaybackSpeed(clampedSpeed);
    debugPrint('HLS播放速率: $clampedSpeed');
  }

  /// 设置播放数据来源 (用于混合模式)
  Future<void> setDataSource(String url) async {
    await dispose();
    await initialize(hlsUrl: url);
  }

  /// 销毁
  Future<void> dispose() async {
    if (_controller != null) {
      _controller!.removeListener(_onVideoPlayerStateChanged);
      await _controller!.pause();
      await _controller!.dispose();
      _controller = null;
    }
    _isInitialized = false;
    _isPlaying = false;
    _isBuffering = false;
    debugPrint('HlsPlayerService 已销毁');
  }
}

/// HLS播放状态
enum HlsPlayState {
  idle,
  loading,
  buffering,
  playing,
  paused,
  ended,
  error,
}

/// HLS播放信息
class HlsPlayInfo {
  final String url;
  final String? title;
  final String? coverUrl;
  final Duration? duration;
  final DateTime? startTime;
  final bool isLive;

  const HlsPlayInfo({
    required this.url,
    this.title,
    this.coverUrl,
    this.duration,
    this.startTime,
    this.isLive = false,
  });
}

/// HLS质量选项
class HlsQualityOption {
  final String name;
  final int width;
  final int height;
  final int bandwidth;
  final String url;

  const HlsQualityOption({
    required this.name,
    required this.width,
    required this.height,
    required this.bandwidth,
    required this.url,
  });

  String get label => '$name (${width}x$height)';
}
