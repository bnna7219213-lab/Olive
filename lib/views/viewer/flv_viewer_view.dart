import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../../services/hls_player_service.dart';
import '../../services/stream_url_service.dart';

/// HTTP-FLV / HLS 观众端观看页面
///
/// 使用 HLS 协议播放（基于 video_player），延迟约 5-10 秒
/// 原 FLV 播放依赖 media_kit 库过大，已迁移至 HLS 方案
class FlvViewerView extends ConsumerStatefulWidget {
  final String roomId;
  final String? flvUrl;
  final String? hlsUrl; // HLS 播放地址
  final String? title;

  const FlvViewerView({
    super.key,
    required this.roomId,
    this.flvUrl,
    this.hlsUrl,
    this.title,
  });

  @override
  ConsumerState<FlvViewerView> createState() => _FlvViewerViewState();
}

class _FlvViewerViewState extends ConsumerState<FlvViewerView> {
  final HlsPlayerService _playerService = HlsPlayerService();

  bool _isInitialized = false;
  bool _showControls = true;
  bool _isBuffering = false;
  bool _hasError = false;
  String _errorMessage = '';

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
      _playerService.onBufferingChanged = (buffering) {
        if (mounted) setState(() => _isBuffering = buffering);
      };
      _playerService.onError = (error) {
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = error;
          });
        }
      };

      // 获取 HLS 播放地址（优先使用传入的 hlsUrl）
      String hlsUrl;
      if (widget.hlsUrl != null && widget.hlsUrl!.isNotEmpty) {
        hlsUrl = widget.hlsUrl!;
      } else {
        hlsUrl = StreamUrlService.buildHlsPlayUrl(roomId: widget.roomId);
      }

      debugPrint('HLS 播放地址: $hlsUrl');

      await _playerService.initialize(hlsUrl: hlsUrl, autoPlay: true);

      if (mounted) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      debugPrint('HLS 初始化失败: $e');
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

        // LIVE 标签
        if (_showControls) _buildLiveIndicator(),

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
          Text('正在加载直播...', style: TextStyle(color: Colors.white70)),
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
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text('播放失败', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white)),
            const SizedBox(height: 8),
            Text(_errorMessage, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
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
            colors: [Colors.black.withAlpha((0.7 * 255).toInt()), Colors.transparent],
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
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveIndicator() {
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
            Text('LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            SizedBox(width: 8),
            Text('HLS', style: TextStyle(color: Colors.white70, fontSize: 10)),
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
            colors: [Colors.black.withAlpha((0.8 * 255).toInt()), Colors.transparent],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: () {
                if (_playerService.isPlaying) {
                  _playerService.pause();
                } else {
                  _playerService.play();
                }
              },
              icon: Icon(
                _playerService.isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
                size: 36,
              ),
            ),
            IconButton(
              onPressed: () {
                if (_playerService.volume > 0) {
                  _playerService.mute();
                } else {
                  _playerService.unmute();
                }
                setState(() {});
              },
              icon: Icon(
                _playerService.volume > 0 ? Icons.volume_up : Icons.volume_off,
                color: Colors.white,
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
            ),
          ],
        ),
      ),
    );
  }
}
