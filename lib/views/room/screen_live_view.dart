/// 投屏直播视图 - WebRTC + WHIP 低延迟方案
///
/// 延迟: <500ms (vs RTMP 的 2-8s)
/// 架构:
///   手机屏幕 → MediaProjection → flutter_webrtc → WHIP → SRS 5.0 → 观众端 WHEP
///
/// 支持:
///   - 实时屏幕画面预览
///   - 画中画 (摄像头叠加)
///   - 低延迟互动 (WebRTC)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../services/game_stream_service.dart';

class ScreenLiveView extends StatefulWidget {
  final String roomId;
  final String streamKey;

  const ScreenLiveView({
    super.key,
    required this.roomId,
    required this.streamKey,
  });

  @override
  State<ScreenLiveView> createState() => _ScreenLiveViewState();
}

class _ScreenLiveViewState extends State<ScreenLiveView> {
  final GameStreamService _streamService = GameStreamService();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();

  // 状态
  bool _isStreaming = false;
  bool _showControls = true;
  Timer? _controlsTimer;

  @override
  void initState() {
    super.initState();
    _initRenderer();
  }

  Future<void> _initRenderer() async {
    await _localRenderer.initialize();
  }

  @override
  void dispose() {
    _localRenderer.dispose();
    _streamService.dispose();
    _controlsTimer?.cancel();
    super.dispose();
  }

  /// 开始直播
  Future<void> _startStream() async {
    setState(() => _isStreaming = true);

    // 设置状态回调
    _streamService.onStateChanged = (state, mode) {
      if (mounted) setState(() {});
    };
    _streamService.onError = (error) {
      if (mounted) _showError(error);
    };

    final success = await _streamService.startStream(
      roomId: widget.roomId,
      width: 1280,
      height: 720,
      frameRate: 30,
      bitrate: 2500000,
    );

    if (success && mounted) {
      // 将屏幕流绑定到渲染器
      final stream = _streamService.screenStream;
      if (stream != null && _streamService.mode.name == 'webrtc') {
        _localRenderer.srcObject = stream;
      }
    } else if (mounted) {
      setState(() => _isStreaming = false);
      _showError(_streamService.errorMessage ?? '直播启动失败');
    }
  }

  /// 停止直播
  Future<void> _stopStream() async {
    await _streamService.stopStream();
    _localRenderer.srcObject = null;
    if (mounted) {
      setState(() => _isStreaming = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    _controlsTimer?.cancel();
    if (_showControls) {
      _controlsTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _showControls = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        child: Stack(
          children: [
            // 屏幕画面预览
            Positioned.fill(
              child: _isStreaming && _streamService.state.name != 'error'
                  ? RTCVideoView(_localRenderer,
                      objectFit: RTCVideoViewObjectFit
                          .RTCVideoViewObjectFitCover)
                  : _buildStartPrompt(),
            ),

            // 顶部控制栏
            if (_showControls) _buildTopBar(),

            // 底部控制栏
            if (_showControls) _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildStartPrompt() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.monitor_heart, size: 80, color: Colors.white38),
          const SizedBox(height: 20),
          const Text('屏幕直播',
              style: TextStyle(color: Colors.white, fontSize: 22)),
          const SizedBox(height: 8),
          Text('点击下方按钮开始直播游戏画面',
              style: TextStyle(color: Colors.white.withAlpha(150), fontSize: 14)),
          const SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: _isStreaming ? _stopStream : _startStream,
            icon: Icon(_isStreaming ? Icons.stop : Icons.play_arrow),
            label: Text(_isStreaming ? '停止直播' : '开始直播'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  _isStreaming ? Colors.red : const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black.withAlpha(180), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => _stopStream().then((_) => Navigator.pop(context)),
            ),
            const Spacer(),
            if (_isStreaming)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 推流模式标签
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _streamService.mode.name == 'webrtc'
                          ? Colors.green.withAlpha(180)
                          : Colors.orange.withAlpha(180),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _streamService.mode.name == 'webrtc' ? 'WebRTC' : 'RTMP',
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _streamService.state == GameStreamState.reconnecting
                          ? Colors.orange.withAlpha(180)
                          : Colors.red.withAlpha(180),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_streamService.state == GameStreamState.reconnecting)
                          const SizedBox(
                            width: 12, height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        else
                          const Icon(Icons.fiber_manual_record, size: 12, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          _streamService.state == GameStreamState.reconnecting
                              ? '重连中...'
                              : '直播中',
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Positioned(
      bottom: MediaQuery.of(context).padding.bottom + 16,
      left: 16,
      right: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 开始/停止
          FloatingActionButton.large(
            onPressed: _isStreaming ? _stopStream : _startStream,
            backgroundColor: _isStreaming ? Colors.red : const Color(0xFF6366F1),
            child:
                Icon(_isStreaming ? Icons.stop : Icons.play_arrow, size: 36),
          ),
        ],
      ),
    );
  }
}
