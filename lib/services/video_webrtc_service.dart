import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// 视频WebRTC服务 - 支持音频+视频的WebRTC连麦
class VideoWebRTCService {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  bool _isInitialized = false;
  bool _isVideoEnabled = true;
  bool _isAudioEnabled = true;

  // 信令服务回调
  Function(RTCSessionDescription sdp)? onLocalSdpCreated;
  Function(RTCIceCandidate candidate)? onIceCandidateReady;
  Function(MediaStream stream)? onRemoteStream;
  Function(RTCPeerConnectionState state)? onConnectionState;
  Function(String error)? onError;

  /// 是否已初始化
  bool get isInitialized => _isInitialized;

  /// 本地媒体流
  MediaStream? get localStream => _localStream;

  /// 远程媒体流
  MediaStream? get remoteStream => _remoteStream;

  /// 本地视频渲染器
  RTCVideoRenderer get localRenderer => _localRenderer;

  /// 远程视频渲染器
  RTCVideoRenderer get remoteRenderer => _remoteRenderer;

  /// 视频是否启用
  bool get isVideoEnabled => _isVideoEnabled;

  /// 音频是否启用
  bool get isAudioEnabled => _isAudioEnabled;

  /// 初始化视频WebRTC服务
  Future<void> initialize({
    bool requireAudio = true,
    bool requireVideo = true,
  }) async {
    try {
      // 初始化渲染器
      await _localRenderer.initialize();
      await _remoteRenderer.initialize();

      // 获取本地媒体流（音频+视频）
      final Map<String, dynamic> mediaConstraints = {
        'audio': requireAudio
            ? {
                'echoCancellation': true,
                'noiseSuppression': true,
                'autoGainControl': true,
                'sampleRate': 48000,
                'channelCount': 2,
              }
            : false,
        'video': requireVideo
            ? {
                'mandatory': {
                  'minWidth': '1280',
                  'minHeight': '720',
                  'minFrameRate': '30',
                  'maxWidth': '1920',
                  'maxHeight': '1080',
                  'maxFrameRate': '30',
                },
                'facingMode': 'user',
                'optional': [],
              }
            : false,
      };

      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);

      // 设置本地预览
      _localRenderer.srcObject = _localStream;

      // 创建PeerConnection
      await _createPeerConnection();

      // 添加本地轨道到连接
      for (final track in _localStream!.getAudioTracks()) {
        _peerConnection!.addTrack(track, _localStream!);
      }
      for (final track in _localStream!.getVideoTracks()) {
        _peerConnection!.addTrack(track, _localStream!);
      }

      _isInitialized = true;
      debugPrint('VideoWebRTCService 初始化成功');
    } catch (e) {
      debugPrint('VideoWebRTCService 初始化失败: $e');
      onError?.call('初始化失败: $e');
      rethrow;
    }
  }

  /// 创建PeerConnection
  Future<void> _createPeerConnection() async {
    final Map<String, dynamic> configuration = {
      'sdpSemantics': 'unified-plan',
      'iceServers': [
        // STUN服务器
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        // TURN服务器（生产环境需要配置）
        // {
        //   'urls': 'turn:your-turn-server.com:3478',
        //   'username': 'user',
        //   'credential': 'password',
        // },
      ],
      'iceCandidatePoolSize': 10,
    };

    _peerConnection = await createPeerConnection(configuration);

    // 监听ICE候选者
    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      debugPrint('ICE候选者: ${candidate.candidate}');
      onIceCandidateReady?.call(candidate);
    };

    // 监听连接状态变化
    _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('连接状态: $state');
      onConnectionState?.call(state);
    };

    // 监听远程轨道
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      debugPrint('收到远程轨道: ${event.track.kind}');
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        _remoteRenderer.srcObject = _remoteStream;
        onRemoteStream?.call(_remoteStream!);
      }
    };

    // 监听ICE连接状态
    _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) {
      debugPrint('ICE连接状态: $state');
    };
  }

  /// 创建Offer（发起方）
  Future<RTCSessionDescription> createOffer() async {
    if (_peerConnection == null) {
      throw Exception('PeerConnection未初始化');
    }

    final Map<String, dynamic> options = {
      'iceRestart': false,
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    };

    final RTCSessionDescription offer =
        await _peerConnection!.createOffer(options);
    await _peerConnection!.setLocalDescription(offer);

    debugPrint('创建Offer成功');
    onLocalSdpCreated?.call(offer);

    return offer;
  }

  /// 创建Answer（应答方）
  Future<RTCSessionDescription> createAnswer() async {
    if (_peerConnection == null) {
      throw Exception('PeerConnection未初始化');
    }

    final Map<String, dynamic> options = {
      'iceRestart': false,
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    };

    final RTCSessionDescription answer =
        await _peerConnection!.createAnswer(options);
    await _peerConnection!.setLocalDescription(answer);

    debugPrint('创建Answer成功');
    onLocalSdpCreated?.call(answer);

    return answer;
  }

  /// 设置远程SDP
  Future<void> setRemoteDescription(RTCSessionDescription sdp) async {
    if (_peerConnection == null) {
      throw Exception('PeerConnection未初始化');
    }

    await _peerConnection!.setRemoteDescription(sdp);
    debugPrint('设置远程SDP成功');
  }

  /// 添加ICE候选者
  Future<void> addIceCandidate(RTCIceCandidate candidate) async {
    if (_peerConnection == null) {
      throw Exception('PeerConnection未初始化');
    }

    await _peerConnection!.addCandidate(candidate);
    debugPrint('添加ICE候选者成功');
  }

  /// 切换摄像头（前后置）
  Future<void> switchCamera() async {
    if (_localStream == null) return;

    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;

    final camera = videoTracks[0];
    await Helper.switchCamera(camera);

    debugPrint('切换摄像头成功');
  }

  /// 切换到指定摄像头
  Future<void> switchToCamera(String deviceId) async {
    if (_localStream == null) return;

    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;

    await Helper.switchCamera(videoTracks[0], deviceId);
  }

  /// 获取可用摄像头列表
  Future<List<dynamic>> getCameras() async {
    return await Helper.cameras;
  }

  /// 启用/禁用视频
  void setVideoEnabled(bool enabled) {
    if (_localStream == null) return;

    final videoTracks = _localStream!.getVideoTracks();
    for (final track in videoTracks) {
      track.enabled = enabled;
    }
    _isVideoEnabled = enabled;
    debugPrint('视频${enabled ? '启用' : '禁用'}');
  }

  /// 启用/禁用音频
  void setAudioEnabled(bool enabled) {
    if (_localStream == null) return;

    final audioTracks = _localStream!.getAudioTracks();
    for (final track in audioTracks) {
      track.enabled = enabled;
    }
    _isAudioEnabled = enabled;
    debugPrint('音频${enabled ? '启用' : '禁用'}');
  }

  /// 静音（禁用音频）
  void muteAudio() => setAudioEnabled(false);

  /// 取消静音（启用音频）
  void unmuteAudio() => setAudioEnabled(true);

  /// 禁用摄像头
  void disableCamera() => setVideoEnabled(false);

  /// 启用摄像头
  void enableCamera() => setVideoEnabled(true);

  /// 获取音频设备列表
  Future<List<MediaDeviceInfo>> getAudioDevices() async {
    return await navigator.mediaDevices.enumerateDevices();
  }

  /// 切换音频设备
  Future<void> selectAudioDevice(String deviceId) async {
    if (_localStream == null) return;

    final audioTracks = _localStream!.getAudioTracks();
    for (final track in audioTracks) {
      await Helper.switchCamera(track, deviceId);
    }
  }

  /// 获取当前音频设备
  Future<String?> getCurrentAudioDevice() async {
    if (_localStream == null) return null;

    final audioTracks = _localStream!.getAudioTracks();
    if (audioTracks.isEmpty) return null;

    final settings = audioTracks[0].getSettings();
    return settings['deviceId'] as String?;
  }

  /// 截图
  Future<Uint8List?> takeSnapshot() async {
    if (_localStream == null) return null;

    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return null;

    // RTCVideoRenderer 在 flutter_webrtc 0.12.x 中不支持 captureFrame
    // 需要通过平台层截图
    debugPrint('截图功能需要平台层实现');
    return null;
  }

  /// 设置美颜/滤镜（需要平台支持）
  Future<void> setFilter(String? filterName) async {
    if (_localStream == null) return;

    final videoTracks = _localStream!.getVideoTracks();
    for (final _ in videoTracks) {
      // WebRTC标准不支持滤镜，需要原生实现
      // 这里预留接口，实际美颜需要在平台层实现
      debugPrint('设置滤镜: $filterName');
    }
  }

  /// 获取连接统计信息
  Future<Map<String, dynamic>> getStats() async {
    if (_peerConnection == null) return {};

    final stats = await _peerConnection!.getStats();
    final Map<String, dynamic> result = {};

    stats.forEach((report) {
      result[report.id] = report.values;
    });

    return result;
  }

  /// 重新发起连接
  Future<void> reconnect() async {
    await close();
    await initialize();
  }

  /// 关闭连接
  Future<void> close() async {
    // 停止本地流
    _localStream?.getTracks().forEach((track) => track.stop());
    _localStream?.dispose();
    _localStream = null;

    // 停止远程流
    _remoteStream?.getTracks().forEach((track) => track.stop());
    _remoteStream?.dispose();
    _remoteStream = null;

    // 关闭PeerConnection
    await _peerConnection?.close();
    _peerConnection = null;

    // 释放渲染器
    _localRenderer.srcObject = null;
    _remoteRenderer.srcObject = null;

    _isInitialized = false;
    debugPrint('VideoWebRTCService 已关闭');
  }

  /// 销毁服务
  Future<void> dispose() async {
    await close();
    await _localRenderer.dispose();
    await _remoteRenderer.dispose();
  }
}

/// WebRTC连接状态扩展
extension RTCPeerConnectionStateExtension on RTCPeerConnectionState {
  String get displayName {
    switch (this) {
      case RTCPeerConnectionState.RTCPeerConnectionStateNew:
        return '新建';
      case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        return '连接中';
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        return '已连接';
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        return '断开';
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        return '失败';
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        return '关闭';
    }
  }

  bool get isConnected =>
      this == RTCPeerConnectionState.RTCPeerConnectionStateConnected;

  bool get isFailed =>
      this == RTCPeerConnectionState.RTCPeerConnectionStateFailed;
}
