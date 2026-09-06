import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../../services/hls_player_service.dart';
import '../../config/server_config.dart';

/// HLS观众端观看页面 - 用于观众观看直播 (CDN分发)
class HlsViewerView extends ConsumerStatefulWidget {
  final String roomId;
  final String? hlsUrl;
  final String? title;

  const HlsViewerView({
    super.key,
    required this.roomId,
    this.hlsUrl,
    this.title,
  });

  @override
  ConsumerState<HlsViewerView> createState() => _HlsViewerViewState();
}

class _HlsViewerViewState extends ConsumerState<HlsViewerView> {
  final HlsPlayerService _playerService = HlsPlayerService();

  bool _isInitialized = false;
  bool _showControls = true;
  bool _isFullscreen = false;
  bool _isBuffering = false;
  bool _hasError = false;
  String _errorMessage = '';

  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  @override
  void dispose() {
    _playerService.dispose();
    super.dispose();
  }

  Future<void> _initializePlayer() async {
    try {
      // 设置回调
      _playerService.onPlayingChanged = (isPlaying) {
        if (mounted) setState(() {});
      };

      _playerService.onBufferingChanged = (isBuffering) {
        if (mounted) setState(() => _isBuffering = isBuffering);
      };

      _playerService.onPositionChanged = (position) {
        if (mounted) setState(() => _currentPosition = position);
      };

      _playerService.onDurationChanged = (duration) {
        if (mounted) setState(() => _totalDuration = duration);
      };

      _playerService.onError = (error) {
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = error;
          });
        }
      };

      // 获取HLS URL - 优先使用传入的URL，否则使用ServerConfig
      String hlsUrl;
      if (widget.hlsUrl != null && widget.hlsUrl!.isNotEmpty) {
        hlsUrl = widget.hlsUrl!;
      } else {
        // 使用ServerConfig生成HLS URL
        // 根据环境选择是否使用低延迟
        final useLowLatency = !ServerConfig.isDevelopment;
        hlsUrl = HlsPlayerService.getHlsUrl(
          app: 'live',
          stream: widget.roomId,
          lowLatency: useLowLatency,
        );
      }

      // 初始化播放器
      await _playerService.initialize(
        hlsUrl: hlsUrl,
        autoPlay: true,
        lowLatency: !ServerConfig.isDevelopment,
      );

      if (mounted) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_hasError) {
      return _buildErrorView();
    }

    if (!_isInitialized) {
      return _buildLoadingView();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // 视频播放器
        GestureDetector(
          onTap: () => setState(() => _showControls = !_showControls),
          child: Center(
            child: _playerService.controller != null &&
                    _playerService.controller!.value.isInitialized
                ? AspectRatio(
                    aspectRatio: _playerService.controller!.value.aspectRatio,
                    child: VideoPlayer(_playerService.controller!),
                  )
                : Container(color: Colors.black),
          ),
        ),

        // 缓冲指示器
        if (_isBuffering)
          const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),

        // 控制栏
        if (_showControls) _buildControls(),

        // 直播信息
        if (_playerService.isLiveStream && _showControls) _buildLiveInfo(),

        // 顶部栏
        if (_showControls) _buildTopBar(),
      ],
    );
  }

  Widget _buildLoadingView() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 16),
          Text(
            '正在加载直播...',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              '播放失败',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              style: const TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _hasError = false;
                  _errorMessage = '';
                });
                _initializePlayer();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withAlpha((0.7 * 255).toInt()),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
            Expanded(
              child: Text(
                widget.title ?? '直播间 ${widget.roomId}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              onPressed: _toggleFullscreen,
              icon: Icon(
                _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).padding.bottom + 16,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withAlpha((0.8 * 255).toInt()),
              Colors.transparent,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 进度条
            if (!_playerService.isLiveStream) _buildProgressBar(),

            // 控制按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // 播放/暂停
                IconButton(
                  onPressed: _togglePlay,
                  icon: Icon(
                    _playerService.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 36,
                  ),
                ),

                // 音量
                IconButton(
                  onPressed: _toggleMute,
                  icon: Icon(
                    _playerService.volume == 0 ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                  ),
                ),

                // 直播跳转
                if (_playerService.isLiveStream)
                  TextButton(
                    onPressed: () => _playerService.seekToLive(),
                    child: const Text(
                      '🔴 跳转最新',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),

                // 全屏
                IconButton(
                  onPressed: _toggleFullscreen,
                  icon: Icon(
                    _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    final position = _currentPosition.inMilliseconds.toDouble();
    final duration = _totalDuration.inMilliseconds.toDouble();

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
        activeTrackColor: Colors.red,
        inactiveTrackColor: Colors.white30,
        thumbColor: Colors.red,
      ),
      child: Slider(
        value: duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0,
        onChanged: (value) {
          final newPosition = Duration(milliseconds: (value * duration).toInt());
          _playerService.seekTo(newPosition);
        },
      ),
    );
  }

  Widget _buildLiveInfo() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'LIVE',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _togglePlay() {
    if (_playerService.isPlaying) {
      _playerService.pause();
    } else {
      _playerService.play();
    }
  }

  void _toggleMute() {
    if (_playerService.volume == 0) {
      _playerService.unmute();
    } else {
      _playerService.mute();
    }
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
  }
}
