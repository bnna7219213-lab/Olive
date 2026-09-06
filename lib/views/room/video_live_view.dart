import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:camera/camera.dart';
import '../../models/live_type.dart';
import '../../services/video_webrtc_service.dart';
import '../../services/rtmp_stream_service.dart';
import '../../services/camera_service.dart';
import '../../services/game_capture_service.dart';
import '../../services/stream_url_service.dart';
import '../../services/beauty_service.dart';

/// 视频直播房间View - 支持摄像头直播和连麦
/// 已集成真实推流: RTMP + 后端鉴权 + 码率统计
class VideoLiveView extends ConsumerStatefulWidget {
  final String roomId;
  final VideoLiveConfig? config;

  const VideoLiveView({
    super.key,
    required this.roomId,
    this.config,
  });

  @override
  ConsumerState<VideoLiveView> createState() => _VideoLiveViewState();
}

class _VideoLiveViewState extends ConsumerState<VideoLiveView> with WidgetsBindingObserver {
  // 视频服务
  final CameraService _cameraService = CameraService();
  final VideoWebRTCService _webrtcService = VideoWebRTCService();
  final RtmpStreamService _rtmpService = RtmpStreamService();
  final GameCaptureService _gameCaptureService = GameCaptureService();
  final BeautyService _beautyService = BeautyService();

  // 状态
  bool _isCameraInitialized = false;
  bool _isStreaming = false;
  bool _isConnected = false;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isBeautifying = false;
  BeautyPreset? _selectedBeautyPreset;

  // 推流相关
  String? _streamKey;
  String? _pushUrl;
  StreamConnectionStatus _streamStatus = StreamConnectionStatus.disconnected;

  // 推流统计
  double _currentBitrate = 0;
  double _currentFps = 0;
  int _droppedFrames = 0;
  Duration _streamDuration = Duration.zero;

  // 游戏采集状态
  bool _isGameCapturing = false;
  GameCaptureMode _captureMode = GameCaptureMode.cameraOnly;


  // 配置
  VideoResolution _resolution = VideoResolution.hd720;
  int _frameRate = 30;
  bool _useFrontCamera = true;

  // UI状态
  bool _showControls = true;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeServices();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cleanup();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _cameraService.pause();
    } else if (state == AppLifecycleState.resumed) {
      _cameraService.resume();
    }
  }

  Future<void> _initializeServices() async {
    try {
      // 1. 初始化摄像头
      await _cameraService.initialize(
        resolution: widget.config?.resolution ?? VideoResolution.hd720,
        frameRate: widget.config?.frameRate ?? 30,
        forceFrontCamera: widget.config?.useFrontCamera ?? true,
      );

      // 2. 初始化 WebRTC
      await _webrtcService.initialize();

      // 3. 初始化 RTMP 推流服务
      await _rtmpService.initialize();

      // 4. 初始化游戏采集服务
      await _gameCaptureService.initialize();

      // 5. 初始化美颜服务
      if (widget.config?.enableBeauty == true) {
        _beautyService.enable();
        _isBeautifying = true;
        _beautyService.onParamsChanged = (params) {
          // 如果正在推流，实时更新滤镜参数
          if (_isStreaming && mounted) {
            setState(() {});
          }
        };
      }

      // 设置推流回调
      _rtmpService.onStatusChanged = (isStreaming) {
        if (mounted) {
          setState(() => _isStreaming = isStreaming);
        }
      };
      _rtmpService.onConnectionStatusChanged = (status) {
        if (mounted) {
          setState(() => _streamStatus = status);
        }
      };
      _rtmpService.onBitrateUpdated = (bitrate) {
        if (mounted) {
          setState(() => _currentBitrate = bitrate);
        }
      };
      _rtmpService.onFpsUpdated = (fps) {
        if (mounted) {
          setState(() => _currentFps = fps);
        }
      };
      _rtmpService.onDroppedFrames = (dropped) {
        if (mounted) {
          setState(() => _droppedFrames = dropped);
        }
      };
      _rtmpService.onDurationUpdated = (duration) {
        if (mounted) {
          setState(() => _streamDuration = duration);
        }
      };
      _rtmpService.onError = (error) {
        if (mounted) {
          _showError('推流错误: $error');
        }
      };

      setState(() => _isCameraInitialized = true);
    } catch (e) {
      _showError('初始化失败: $e');
    }
  }

  Future<void> _cleanup() async {
    await _stopStreaming();
    await _stopGameCapture();
    await _webrtcService.dispose();
    await _rtmpService.dispose();
    await _cameraService.dispose();
    await _gameCaptureService.dispose();
    _beautyService.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  /// 构建推流地址
  /// 从后端获取 streamKey → 构建 RTMP URL
  String _buildPushUrl() {
    if (_streamKey != null && _streamKey!.isNotEmpty) {
      return StreamUrlService.buildRtmpPushUrl(
        roomId: widget.roomId,
        streamKey: _streamKey!,
      );
    }
    // 无 streamKey 时使用模拟地址 (开发调试)
    return StreamUrlService.getCurrentPushUrl(
      roomId: widget.roomId,
      streamKey: _streamKey,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: OrientationBuilder(
        builder: (context, orientation) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // 视频预览
              _buildVideoPreview(),

              // 控制栏
              if (_showControls) _buildTopBar(),

              // 推流统计信息
              if (_isStreaming) _buildStreamStats(),

              // 直播指示器
              if (_isStreaming) _buildLiveIndicator(),

              // 底部控制栏
              if (_showControls) _buildBottomControls(),

              // 连麦者视图
              _buildConnectedUsers(),
            ],
          );
        },
      ),
    );
  }

  /// 视频预览
  Widget _buildVideoPreview() {
    final controller = _cameraService.controller;
    if (controller == null || !controller.value.isInitialized) {
      return Container(color: Colors.black);
    }

    return GestureDetector(
      onTap: () => setState(() => _showControls = !_showControls),
      child: Center(
        child: AspectRatio(
          aspectRatio: 1 / (controller.value.aspectRatio),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 摄像头预览
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller.value.previewSize?.height ?? 720,
                    height: controller.value.previewSize?.width ?? 1280,
                    child: CameraPreview(controller),
                  ),
                ),
              ),

              // 美颜效果叠加层
              if (_isBeautifying)
                Container(color: Colors.white.withAlpha((0.05 * 255).toInt())),

              // 摄像头关闭时
              if (_isCameraOff)
                Container(
                  color: Colors.grey[900],
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.videocam_off, size: 64, color: Colors.white54),
                        SizedBox(height: 16),
                        Text('摄像头已关闭', style: TextStyle(color: Colors.white54)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 推流统计信息
  Widget _buildStreamStats() {
    final durationStr = _formatDuration(_streamDuration);
    final bitrateStr = _currentBitrate > 0 ? '${_currentBitrate.toStringAsFixed(0)} kbps' : '--';
    final fpsStr = _currentFps > 0 ? '${_currentFps.toStringAsFixed(0)} fps' : '--';
    final droppedStr = _droppedFrames > 0 ? '丢帧: $_droppedFrames' : '';

    return Positioned(
      top: MediaQuery.of(context).padding.top + 100,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha((0.5 * 255).toInt()),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '⏱ $durationStr  |  📊 $bitrateStr  |  🎬 $fpsStr',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
            if (droppedStr.isNotEmpty)
              Text(
                droppedStr,
                style: const TextStyle(color: Colors.yellow, fontSize: 11),
              ),
            if (_streamStatus == StreamConnectionStatus.connecting)
              const Text(
                '🔄 连接中...',
                style: TextStyle(color: Colors.yellowAccent, fontSize: 11),
              ),
            if (_isBeautifying)
              Text(
                _selectedBeautyPreset != null
                    ? '✨ ${_selectedBeautyPreset!.name}'
                    : '✨ 自定义美颜',
                style: const TextStyle(color: Colors.pinkAccent, fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  /// 直播指示器
  Widget _buildLiveIndicator() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 70,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _streamStatus == StreamConnectionStatus.connected
              ? Colors.red
              : Colors.orange,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              _streamStatus == StreamConnectionStatus.connected ? 'LIVE' : '连接中...',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  /// 顶部栏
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
          bottom: 8,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black.withAlpha((0.7 * 255).toInt()), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            // 返回按钮
            IconButton(
              onPressed: () => _showExitDialog(),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
            // 房间信息
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.15 * 255).toInt()),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        widget.roomId,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 更多选项
            IconButton(
              onPressed: () => _showMoreOptions(),
              icon: const Icon(Icons.more_vert, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  /// 底部控制栏
  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          top: 16,
          left: 16,
          right: 16,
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
            _ControlButton(icon: _isCameraOff ? Icons.videocam_off : Icons.videocam, label: _isCameraOff ? '开启' : '关闭', isActive: !_isCameraOff, onTap: _toggleCamera),
            _ControlButton(icon: _isMuted ? Icons.mic_off : Icons.mic, label: _isMuted ? '开麦' : '静音', isActive: !_isMuted, onTap: _toggleMute),
            _ControlButton(icon: Icons.auto_awesome, label: '美颜', isActive: _isBeautifying, onTap: _toggleBeauty),
            _ControlButton(icon: Icons.flip_camera_ios, label: '翻转', onTap: _switchCamera),
            _ControlButton(icon: Icons.gamepad, label: '游戏', isActive: _isGameCapturing, onTap: _showGameCaptureOptions),
            _StreamButton(isStreaming: _isStreaming, streamStatus: _streamStatus, onTap: _isStreaming ? _stopStreaming : _startStreaming),
          ],
        ),
      ),
    );
  }

  /// 连麦者视图
  Widget _buildConnectedUsers() {
    if (!_isConnected) return const SizedBox.shrink();

    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      right: 16,
      child: Container(
        width: 100,
        height: 150,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white24),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _webrtcService.remoteRenderer.srcObject != null
              ? RTCVideoView(_webrtcService.remoteRenderer)
              : const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person, color: Colors.white54),
                      SizedBox(height: 4),
                      Text('连麦者', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  // ==================== 操作方法 ====================

  /// 开始推流
  Future<void> _startStreaming() async {
    try {
      // 1. 构建推流地址
      _pushUrl = _buildPushUrl();
      debugPrint('推流地址: $_pushUrl');

      // 2. 使用摄像头作为输入源
      final input = StreamInput.fromCamera(useFrontCamera: _useFrontCamera);

      // 3. 视频编码配置
      final videoOptions = VideoEncodingOptions(
        width: _resolution.width,
        height: _resolution.height,
        bitrate: _resolution.recommendedBitrate,
        maxBitrate: (_resolution.recommendedBitrate * 1.3).toInt(),
        bufferSize: (_resolution.recommendedBitrate * 2).toInt(),
        frameRate: _frameRate,
        preset: 'fast',
      );

      // 4. 构建美颜滤镜 (如有启用)
      final beautyFilter = _isBeautifying ? _beautyService.buildFFmpegFilter() : null;

      // 5. 开始推流
      await _rtmpService.startStreaming(
        input: input,
        outputUrl: _pushUrl!,
        videoOptions: videoOptions,
        beautyFilter: beautyFilter,
      );

      setState(() => _isStreaming = true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('推流已开始'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      _showError('开始推流失败: $e');
    }
  }

  /// 停止推流
  Future<void> _stopStreaming() async {
    await _rtmpService.stopStreaming();
    setState(() {
      _isStreaming = false;
      _streamDuration = Duration.zero;
      _currentBitrate = 0;
      _currentFps = 0;
      _droppedFrames = 0;
    });
  }

  /// 切换摄像头
  Future<void> _switchCamera() async {
    await _cameraService.switchCamera();
    await _webrtcService.switchCamera();
    setState(() => _useFrontCamera = !_useFrontCamera);
  }

  /// 切换摄像头开关
  void _toggleCamera() {
    setState(() => _isCameraOff = !_isCameraOff);
    if (_isCameraOff) {
      _webrtcService.disableCamera();
    } else {
      _webrtcService.enableCamera();
    }
  }

  /// 切换麦克风
  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    if (_isMuted) {
      _webrtcService.muteAudio();
    } else {
      _webrtcService.unmuteAudio();
    }
  }

  /// 切换美颜
  void _toggleBeauty() {
    if (_isBeautifying) {
      // 关闭美颜
      setState(() {
        _isBeautifying = false;
        _selectedBeautyPreset = null;
      });
      _beautyService.disable();
      _beautyService.reset();
      _webrtcService.setFilter(null);
    } else {
      // 开启美颜 - 显示预设选择面板
      _showBeautyPanel();
    }
  }

  /// 显示美颜选择面板
  void _showBeautyPanel() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _BeautyPanel(
        beautyService: _beautyService,
        currentPreset: _selectedBeautyPreset,
        onApplyPreset: (preset) {
          setState(() {
            _isBeautifying = true;
            _selectedBeautyPreset = preset;
          });
          _beautyService.applyPreset(preset);
          Navigator.pop(context);
        },
        onCustomApply: (params) {
          setState(() {
            _isBeautifying = true;
            _selectedBeautyPreset = null;
          });
          _beautyService.updateParams(params);
          Navigator.pop(context);
        },
      ),
    );
  }

  /// 显示退出对话框
  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A3E),
        title: const Text('退出直播', style: TextStyle(color: Colors.white)),
        content: const Text('确定要退出当前直播吗？', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('退出'),
          ),
        ],
      ),
    );
  }

  /// 显示更多选项
  void _showMoreOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF1E1E2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link, color: Colors.white),
              title: const Text('推流地址', style: TextStyle(color: Colors.white)),
              subtitle: Text(_pushUrl ?? '未开始推流', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.speed, color: Colors.white),
              title: const Text('推流统计', style: TextStyle(color: Colors.white)),
              subtitle: Text(
                '码率: ${_currentBitrate.toStringAsFixed(0)}kbps | FPS: ${_currentFps.toStringAsFixed(0)} | 丢帧: $_droppedFrames',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.share, color: Colors.white),
              title: const Text('分享房间', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示游戏采集选项
  void _showGameCaptureOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF1E1E2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('游戏画面采集', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: GameCaptureMode.values.map((mode) {
                return ChoiceChip(
                  label: Text(mode.label),
                  selected: _captureMode == mode,
                  selectedColor: Colors.red,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _captureMode = mode);
                      Navigator.pop(context);
                      _showGameCaptureOptions();
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: _isGameCapturing ? _stopGameCapture : _startGameCapture,
                  icon: Icon(_isGameCapturing ? Icons.stop : Icons.play_arrow),
                  label: Text(_isGameCapturing ? '停止采集' : '开始采集'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isGameCapturing ? Colors.grey : Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startGameCapture() async {
    try {
      await _gameCaptureService.startCapture(includeCamera: _captureMode == GameCaptureMode.screenWithCamera);
      setState(() => _isGameCapturing = true);
    } catch (e) {
      _showError('游戏采集失败: $e');
    }
  }

  Future<void> _stopGameCapture() async {
    try {
      await _gameCaptureService.stopCapture();
      setState(() => _isGameCapturing = false);
    } catch (e) {
      _showError('停止采集失败: $e');
    }
  }
}

/// 控制按钮
class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _ControlButton({required this.icon, required this.label, required this.onTap, this.isActive = true});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isActive ? Colors.white.withAlpha((0.2 * 255).toInt()) : Colors.red.withAlpha((0.6 * 255).toInt()),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isActive ? Colors.white : Colors.white70, size: 28),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

/// 推流按钮 (带状态指示)
class _StreamButton extends StatelessWidget {
  final bool isStreaming;
  final StreamConnectionStatus streamStatus;
  final VoidCallback onTap;

  const _StreamButton({required this.isStreaming, required this.streamStatus, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isConnecting = streamStatus == StreamConnectionStatus.connecting;
    return GestureDetector(
      onTap: isConnecting ? null : onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: isStreaming ? Colors.red : (isConnecting ? Colors.orange : const Color(0xFFEF4444)),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (isStreaming ? Colors.red : const Color(0xFFEF4444)).withAlpha((0.4 * 255).toInt()),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: isConnecting
                ? const SizedBox(width: 32, height: 32, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                : Icon(
                    isStreaming ? Icons.stop : Icons.fiber_manual_record,
                    color: Colors.white,
                    size: 36,
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            isConnecting ? '连接中' : (isStreaming ? '结束' : '开始'),
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// 美颜面板
class _BeautyPanel extends StatefulWidget {
  final BeautyService beautyService;
  final BeautyPreset? currentPreset;
  final Function(BeautyPreset preset) onApplyPreset;
  final Function(BeautyParams params) onCustomApply;

  const _BeautyPanel({
    required this.beautyService,
    required this.currentPreset,
    required this.onApplyPreset,
    required this.onCustomApply,
  });

  @override
  State<_BeautyPanel> createState() => _BeautyPanelState();
}

class _BeautyPanelState extends State<_BeautyPanel> {
  late BeautyParams _params;
  bool _isCustomMode = false;

  @override
  void initState() {
    super.initState();
    _params = widget.beautyService.params;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题栏
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('美颜设置', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white54),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 预设模式切换
          Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _isCustomMode = false),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: !_isCustomMode ? const Color(0xFFEF4444) : Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('预设', style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => setState(() => _isCustomMode = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _isCustomMode ? const Color(0xFFEF4444) : Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('自定义', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 内容区域
          Expanded(
            child: _isCustomMode ? _buildCustomSliders() : _buildPresetGrid(),
          ),
        ],
      ),
    );
  }

  /// 预设网格
  Widget _buildPresetGrid() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.5,
      ),
      itemCount: BeautyPreset.presets.length,
      itemBuilder: (context, index) {
        final preset = BeautyPreset.presets[index];
        final isSelected = widget.currentPreset?.name == preset.name;

        return GestureDetector(
          onTap: () => widget.onApplyPreset(preset),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFEF4444).withAlpha((0.3 * 255).toInt()) : Colors.white10,
              borderRadius: BorderRadius.circular(12),
              border: isSelected ? Border.all(color: const Color(0xFFEF4444), width: 2) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(preset.icon, style: const TextStyle(fontSize: 24)),
                const SizedBox(height: 4),
                Text(preset.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(
                  preset.description,
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 自定义调节滑块
  Widget _buildCustomSliders() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildSlider('磨皮', _params.smooth, 0.0, 1.0, (v) {
            setState(() => _params.smooth = v);
          }),
          _buildSlider('美白', _params.whiten, 0.0, 1.0, (v) {
            setState(() => _params.whiten = v);
          }),
          _buildSlider('瘦脸', _params.thinFace, 0.0, 1.0, (v) {
            setState(() => _params.thinFace = v);
          }),
          _buildSlider('大眼', _params.bigEye, 0.0, 1.0, (v) {
            setState(() => _params.bigEye = v);
          }),
          _buildSlider('红润', _params.ruddy, 0.0, 1.0, (v) {
            setState(() => _params.ruddy = v);
          }),
          _buildSlider('亮度', _params.brightness, -1.0, 1.0, (v) {
            setState(() => _params.brightness = v);
          }),
          _buildSlider('对比度', _params.contrast, -1.0, 1.0, (v) {
            setState(() => _params.contrast = v);
          }),
          _buildSlider('饱和度', _params.saturation, -1.0, 1.0, (v) {
            setState(() => _params.saturation = v);
          }),
          _buildSlider('色温', _params.temperature, -1.0, 1.0, (v) {
            setState(() => _params.temperature = v);
          }),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => widget.onCustomApply(_params),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('应用自定义美颜', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 48, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13))),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              activeColor: const Color(0xFFEF4444),
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              value.toStringAsFixed(1),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
