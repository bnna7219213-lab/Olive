import 'dart:async';

import 'package:flutter/material.dart';
import 'package:demo/config/server_config.dart';
import 'package:demo/services/screen_stream_coordinator.dart';

/// 推流测试页面
///
/// 提供两个推流入口：
/// 1. 测试图案推流（test 入口，保留用于验证 RTMP 链路）
/// 2. 屏幕采集 + 推流（完整实现：MediaProjection → MediaCodec → FFmpegKit → RTMP）
class StreamTestPage extends StatefulWidget {
  const StreamTestPage({super.key});

  @override
  State<StreamTestPage> createState() => _StreamTestPageState();
}

class _StreamTestPageState extends State<StreamTestPage> {
  final _coordinator = ScreenStreamCoordinator();
  final _roomIdController = TextEditingController(text: 'test_room');
  final _streamKeyController = TextEditingController(text: 'key_001');

  String _status = '就绪';
  bool _isLoading = false;
  StreamMode _currentMode = StreamMode.testPattern;

  @override
  void initState() {
    super.initState();
    _initCoordinator();
  }

  Future<void> _initCoordinator() async {
    try {
      await _coordinator.initialize();
      _coordinator.onStreamingStarted = _onStreamingStarted;
      _coordinator.onStreamingStopped = _onStreamingStopped;
      _coordinator.onError = _onError;
      if (mounted) setState(() {});
      debugPrint('StreamTestPage: coordinator initialized');
    } catch (e) {
      _setStatus('初始化失败: $e');
    }
  }

  void _onStreamingStarted() {
    _setStatus('推流中... (${_coordinator.currentMode.name})');
    if (mounted) setState(() => _isLoading = false);
  }

  void _onStreamingStopped() {
    _setStatus('已停止');
    if (mounted) setState(() => _isLoading = false);
  }

  void _onError(String error) {
    _setStatus('错误: $error');
    if (mounted) setState(() => _isLoading = false);
  }

  void _setStatus(String s) {
    if (mounted) setState(() => _status = s);
    debugPrint('StreamTestPage: $_status');
  }

  Future<void> _startTestPattern() async {
    if (_isLoading) return;
    final roomId = _roomIdController.text.trim();
    final streamKey = _streamKeyController.text.trim();
    if (roomId.isEmpty || streamKey.isEmpty) {
      _setStatus('请填写 Room ID 和 Stream Key');
      return;
    }
    setState(() => _isLoading = true);
    _setStatus('正在启动测试图案推流...');
    try {
      await _coordinator.startScreenLive(
        roomId: roomId,
        streamKey: streamKey,
        enablePip: false,
      );
      _currentMode = StreamMode.testPattern;
    } catch (e) {
      _setStatus('启动失败: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _startScreenCapture() async {
    if (_isLoading) return;
    final roomId = _roomIdController.text.trim();
    final streamKey = _streamKeyController.text.trim();
    if (roomId.isEmpty || streamKey.isEmpty) {
      _setStatus('请填写 Room ID 和 Stream Key');
      return;
    }
    setState(() => _isLoading = true);
    _setStatus('正在启动屏幕采集推流...\n（请授权屏幕录制权限）');
    try {
      await _coordinator.startScreenCaptureStreaming(
        roomId: roomId,
        streamKey: streamKey,
        enablePip: false,
      );
      _currentMode = StreamMode.screenCapture;
    } catch (e) {
      _setStatus('启动失败: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _stopStreaming() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    _setStatus('正在停止推流...');
    try {
      await _coordinator.stopScreenLive();
    } catch (e) {
      _setStatus('停止失败: $e');
      setState(() => _isLoading = false);
    }
  }

  String get _rtmpPreview {
    final roomId = _roomIdController.text.trim();
    final streamKey = _streamKeyController.text.trim();
    if (roomId.isEmpty || streamKey.isEmpty) return '请填写参数';
    final url = ServerConfig.rtmpUrl(app: 'live', stream: '${roomId}_$streamKey');
    return url;
  }

  @override
  Widget build(BuildContext context) {
    final isStreaming = _coordinator.isStreaming;

    return Scaffold(
      appBar: AppBar(
        title: const Text('推流测试'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showInfoDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildConfigCard(),
          const SizedBox(height: 16),
          _buildActionCard(isStreaming),
          const SizedBox(height: 16),
          _buildStatusCard(),
          const SizedBox(height: 16),
          _buildPreviewCard(),
        ],
      ),
    );
  }

  Widget _buildConfigCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             const Text('推流配置', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            TextField(
              controller: _roomIdController,
              decoration: const InputDecoration(
                labelText: 'Room ID',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _streamKeyController,
              decoration: const InputDecoration(
                labelText: 'Stream Key',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'RTMP 端口: ${ServerConfig.rtmpPort}',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(bool isStreaming) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('推流操作', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            // 测试图案推流（test 入口）
            ElevatedButton.icon(
              onPressed: (isStreaming || _isLoading) ? null : _startTestPattern,
              icon: const Icon(Icons.bug_report),
              label: const Text('① 测试图案推流 (test)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[50],
                foregroundColor: Colors.blue[800],
              ),
            ),
            const SizedBox(height: 8),
            // 屏幕采集 + 推流（完整方案）
            ElevatedButton.icon(
              onPressed: (isStreaming || _isLoading) ? null : _startScreenCapture,
              icon: const Icon(Icons.videocam),
              label: const Text('② 屏幕采集 + 推流（完整方案）'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[50],
                foregroundColor: Colors.green[800],
              ),
            ),
            const SizedBox(height: 8),
            // 停止推流
            ElevatedButton.icon(
              onPressed: (!isStreaming || _isLoading) ? null : _stopStreaming,
              icon: const Icon(Icons.stop),
              label: const Text('停止推流'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[50],
                foregroundColor: Colors.red[800],
              ),
            ),
            if (_isLoading) ...[
              const SizedBox(height: 12),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final isStreaming = _coordinator.isStreaming;
    final isCapturing = _coordinator.isCapturing;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('状态', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  isStreaming
                      ? Icons.fiber_manual_record
                      : Icons.radio_button_unchecked,
                  color: isStreaming ? Colors.red : Colors.grey,
                  size: 12,
                ),
                const SizedBox(width: 8),
                Text(isStreaming ? '推流中' : '未推流'),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  isCapturing ? Icons.videocam : Icons.videocam_outlined,
                  color: isCapturing ? Colors.green : Colors.grey,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(isCapturing ? '屏幕采集中' : '未采集'),
              ],
            ),
            const SizedBox(height: 4),
            Text('模式: ${_currentMode.name}'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(_status, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('RTMP 推流地址预览', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            SelectableText(
              _rtmpPreview,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('推流方案说明'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('① 测试图案推流（test 入口）', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('使用 FFmpegKit 生成测试图案（testsrc）推流到 RTMP 服务器。用于验证 RTMP 链路是否正常工作。'),
              SizedBox(height: 12),
              Text('② 屏幕采集 + 推流（完整方案）', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('架构：MediaProjection → MediaCodec(H.264) → 写入 H.264 文件 → FFmpegKit → RTMP Server\n\n首次运行会弹出屏幕录制权限授权对话框。'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _roomIdController.dispose();
    _streamKeyController.dispose();
    _coordinator.dispose();
    super.dispose();
    debugPrint('StreamTestPage: disposed');
  }
}
