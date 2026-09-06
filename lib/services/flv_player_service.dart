import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import '../config/server_config.dart';

/// HTTP-FLV / HLS 播放器服务（已迁移至 HLS 方案）
///
/// 原使用 media_kit 实现 FLV 播放，因 media_kit 包体积过大（约 15-20MB/ABI），
/// 现迁移至 video_player 播放 HLS 流。延迟略高（5-10秒 vs 1-3秒），但包体积大幅减小。
class FlvPlayerService {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isBuffering = false;

  // 回调
  Function(bool isPlaying)? onPlayingChanged;
  Function(bool isBuffering)? onBufferingChanged;
  Function(String error)? onError;

  bool get isInitialized => _isInitialized;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  VideoPlayerController? get controller => _controller;
  Duration get position => _controller?.value.position ?? Duration.zero;
  Duration get duration => _controller?.value.duration ?? Duration.zero;

  /// 获取 HLS 播放 URL
  static String getFlvUrl({
    required String app,
    required String stream,
  }) {
    return ServerConfig.hlsUrl(app: app, stream: stream);
  }

  /// 初始化 HLS 播放
  Future<void> initialize({
    required String flvUrl,
    bool autoPlay = true,
  }) async {
    try {
      if (_isInitialized) {
        await _controller?.pause();
        await _controller?.dispose();
      }

      debugPrint('播放器初始化: $flvUrl');

      _controller = VideoPlayerController.networkUrl(Uri.parse(flvUrl));
      await _controller!.initialize();

      _isInitialized = true;

      // 收听播放状态
      _controller!.addListener(() {
        if (_controller == null) return;
        final value = _controller!.value;

        final wasPlaying = _isPlaying;
        final wasBuffering = _isBuffering;

        _isPlaying = value.isPlaying;
        _isBuffering = value.isBuffering;

        if (wasPlaying != _isPlaying) {
          onPlayingChanged?.call(_isPlaying);
        }
        if (wasBuffering != _isBuffering) {
          onBufferingChanged?.call(_isBuffering);
        }

        if (value.hasError) {
          debugPrint('播放错误: ${value.errorDescription}');
          onError?.call(value.errorDescription ?? '未知错误');
        }
      });

      if (autoPlay) {
        await _controller!.play();
      }

      debugPrint('播放器初始化成功');
    } catch (e) {
      debugPrint('播放器初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }

  /// 使用 app/stream 初始化
  Future<void> initializeWithStream({
    required String app,
    required String stream,
    bool autoPlay = true,
  }) async {
    final url = getFlvUrl(app: app, stream: stream);
    await initialize(flvUrl: url, autoPlay: autoPlay);
  }

  /// 开始播放
  Future<void> play() async {
    await _controller?.play();
    _isPlaying = true;
    onPlayingChanged?.call(true);
  }

  /// 暂停播放
  Future<void> pause() async {
    await _controller?.pause();
    _isPlaying = false;
    onPlayingChanged?.call(false);
  }

  /// 停止播放
  Future<void> stop() async {
    await _controller?.pause();
    await _controller?.seekTo(Duration.zero);
    _isPlaying = false;
    _isBuffering = false;
    onPlayingChanged?.call(false);
    onBufferingChanged?.call(false);
  }

  /// 设置音量 (0.0 - 1.0)
  Future<void> setVolume(double volume) async {
    await _controller?.setVolume(volume);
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
    await _controller?.setPlaybackSpeed(speed);
  }

  /// 销毁
  Future<void> dispose() async {
    if (_controller != null) {
      _controller!.removeListener(() {});
      await _controller!.pause();
      await _controller!.dispose();
      _controller = null;
    }
    _isInitialized = false;
    _isPlaying = false;
    _isBuffering = false;
    debugPrint('FlvPlayerService 已销毁');
  }
}
