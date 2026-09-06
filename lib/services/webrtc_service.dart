import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// 音频质量配置
class AudioQualityConfig {
  final int sampleRate;
  final int channelCount;
  final bool echoCancellation;
  final bool noiseSuppression;
  final bool autoGainControl;

  const AudioQualityConfig({
    this.sampleRate = 48000,
    this.channelCount = 2,
    this.echoCancellation = true,
    this.noiseSuppression = true,
    this.autoGainControl = true,
  });

  Map<String, dynamic> toMediaConstraints() => {
    'sampleRate': sampleRate,
    'channelCount': channelCount,
    'echoCancellation': echoCancellation,
    'noiseSuppression': noiseSuppression,
    'autoGainControl': autoGainControl,
  };
}

/// WebRTC连麦回调
abstract class WebRTCCallback {
  void onLocalStream(MediaStream stream);
  void onRemoteStream(String peerId, MediaStream stream);
  void onPeerConnected(String peerId);
  void onPeerDisconnected(String peerId);
  void onError(String error);
  void onSpeakingChange(String peerId, bool isSpeaking);
}

/// WebRTC服务 - 支持多人连麦（SFU架构）
class WebRTCService {
  MediaStream? _localStream;

  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, MediaStream> _remoteStreams = {};

  WebRTCCallback? _callback;
  bool _isMuted = false;
  bool _isSpeaking = false;

  final AudioQualityConfig audioConfig;

  // ICE服务器配置
  final Map<String, dynamic> _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      // 增加企业级 TURN 服务器支持，确保对称 NAT 连通性
      {
        'urls': 'turn:your-turn-server.com:3478',
        'username': 'app_user',
        'credential': 'app_password',
      },
    ],
    'iceTransportPolicy': 'all', // 强制包含 relay 候选者
    'bundlePolicy': 'max-bundle',
    'rtcpMuxPolicy': 'require',
  };

  /// 优雅释放所有 WebRTC 资源
  Future<void> dispose() async {
    try {
      // 1. 关闭所有 PeerConnection
      for (var pc in _peerConnections.values) {
        await pc.close();
      }
      _peerConnections.clear();

      // 2. 停止本地流轨道并释放
      if (_localStream != null) {
        _localStream!.getTracks().forEach((track) {
          track.stop();
        });
        await _localStream!.dispose();
        _localStream = null;
      }

      // 3. 释放远程流
      _remoteStreams.clear();
      
      print('WebRTC 资源已完全释放');
    } catch (e) {
      print('WebRTC 释放失败: $e');
    }
  }

  /// 音频约束配置（48kHz立体声，支持AEC/NS/AGC）
  static const Map<String, dynamic> _audioConstraints = {
    'audio': {
      'sampleRate': 48000,
      'channelCount': 2,
      'echoCancellation': true,
      'noiseSuppression': true,
      'autoGainControl': true,
    },
    'video': false,
  };

  WebRTCService({
    AudioQualityConfig? config,
  })  : audioConfig = config ?? const AudioQualityConfig();

  /// 设置回调
  void setCallback(WebRTCCallback callback) {
    _callback = callback;
  }

  /// 创建本地音频流
  Future<MediaStream> createLocalStream() async {
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(_audioConstraints);
      _callback?.onLocalStream(_localStream!);

      // 监听音频级别变化（用于说话检测）
      _startSpeakingDetection();

      return _localStream!;
    } catch (e) {
      _callback?.onError('创建本地流失败: $e');
      rethrow;
    }
  }

  /// 获取本地流
  MediaStream? get localStream => _localStream;

  /// 是否静音
  bool get isMuted => _isMuted;

  /// 是否在说话
  bool get isSpeaking => _isSpeaking;

  /// 切换静音
  void toggleMute() {
    if (_localStream == null) return;

    _isMuted = !_isMuted;
    final audioTracks = _localStream!.getAudioTracks();
    for (final track in audioTracks) {
      track.enabled = !_isMuted;
    }
  }

  /// 设置静音状态
  void setMuted(bool muted) {
    if (_localStream == null) return;

    _isMuted = muted;
    final audioTracks = _localStream!.getAudioTracks();
    for (final track in audioTracks) {
      track.enabled = !muted;
    }
  }

  /// 启动说话检测
  void _startSpeakingDetection() {
    // WebRTC 不直接提供音量检测，需要通过 AudioContext
    // 这里简化处理，实际项目中可能需要额外的音量检测逻辑
    _isSpeaking = !_isMuted;
  }

  /// 创建与远端用户的连接（用于SFU模式）
  Future<RTCPeerConnection> _createPeerConnectionForPeer(String peerId) async {
    final pc = await createPeerConnection(_iceServers, _config);

    // 添加本地流
    if (_localStream != null) {
      final transceivers = await pc.getTransceivers();
      if (transceivers.isNotEmpty) {
        transceivers.first.setDirection(TransceiverDirection.SendRecv);
      }
      _localStream!.getTracks().forEach((track) {
        pc.addTrack(track, _localStream!);
      });
    }

    // 监听ICE候选
    pc.onIceCandidate = (candidate) {
      _callback?.onError('ICE Candidate: ${candidate.candidate}'); // 用于调试
    };

    // 监听远端流
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStreams[peerId] = event.streams.first;
        _callback?.onRemoteStream(peerId, event.streams.first);
      }
    };

    // 监听连接状态
    pc.onConnectionState = (state) {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          _callback?.onPeerConnected(peerId);
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
          _callback?.onPeerDisconnected(peerId);
          break;
        default:
          break;
      }
    };

    _peerConnections[peerId] = pc;
    return pc;
  }

  static final Map<String, dynamic> _config = {
    'mandatory': {},
    'optional': [
      {'DtlsSrtpKeyAgreement': true},
      {'RtpDataChannels': false},
    ],
  };

  /// 创建Offer（发起连麦）
  Future<String> createOffer(String peerId) async {
    final pc = await _createPeerConnectionForPeer(peerId);

    final offer = await pc.createOffer({});
    await pc.setLocalDescription(offer);

    return offer.sdp ?? '';
  }

  /// 创建Answer（响应连麦）
  Future<String> createAnswer(String peerId, String offerSdp) async {
    final pc = await _createPeerConnectionForPeer(peerId);

    // 设置远端描述（Offer）
    await pc.setRemoteDescription(
      RTCSessionDescription(offerSdp, 'offer'),
    );

    // 创建Answer
    final answer = await pc.createAnswer({});
    await pc.setLocalDescription(answer);

    return answer.sdp ?? '';
  }

  /// 处理Answer
  Future<void> handleAnswer(String peerId, String answerSdp) async {
    final pc = _peerConnections[peerId];
    if (pc != null) {
      await pc.setRemoteDescription(
        RTCSessionDescription(answerSdp, 'answer'),
      );
    }
  }

  /// 添加ICE候选
  Future<void> addIceCandidate(String peerId, Map<String, dynamic> candidate) async {
    final pc = _peerConnections[peerId];
    if (pc != null) {
      final iceCandidate = RTCIceCandidate(
        candidate['candidate'] as String,
        candidate['sdpMid'] as String?,
        candidate['sdpMLineIndex'] as int? ?? 0,
      );
      await pc.addCandidate(iceCandidate);
    }
  }

  /// 获取远端流
  MediaStream? getRemoteStream(String peerId) => _remoteStreams[peerId];

  /// 获取所有远端流
  Map<String, MediaStream> get allRemoteStreams => Map.unmodifiable(_remoteStreams);

  /// 断开与某个用户的连接
  Future<void> disconnectPeer(String peerId) async {
    final pc = _peerConnections.remove(peerId);
    if (pc != null) {
      await pc.close();
    }
    _remoteStreams.remove(peerId);
  }

  /// 断开所有连接
  Future<void> disconnectAll() async {
    for (final pc in _peerConnections.values) {
      await pc.close();
    }
    _peerConnections.clear();
    _remoteStreams.clear();
  }
}

/// 简化的连麦管理（用于单人房间模式）
class SimpleCallManager {
  final WebRTCService _webrtc;
  final void Function(String, MediaStream)? onRemoteStream;

  SimpleCallManager(this._webrtc, {this.onRemoteStream}) {
    _webrtc.setCallback(_CallbackImpl(this));
  }

  Future<void> startLocalStream() => _webrtc.createLocalStream();

  Future<String> createOffer() => _webrtc.createOffer('sfu');

  Future<String> createAnswer(String offerSdp) => _webrtc.createAnswer('sfu', offerSdp);

  Future<void> handleAnswer(String answerSdp) => _webrtc.handleAnswer('sfu', answerSdp);

  void toggleMute() => _webrtc.toggleMute();

  void dispose() => _webrtc.dispose();

  void _onRemoteStream(String peerId, MediaStream stream) {
    onRemoteStream?.call(peerId, stream);
  }
}

class _CallbackImpl implements WebRTCCallback {
  final SimpleCallManager _manager;

  _CallbackImpl(this._manager);

  @override
  void onLocalStream(MediaStream stream) {}

  @override
  void onRemoteStream(String peerId, MediaStream stream) {
    _manager._onRemoteStream(peerId, stream);
  }

  @override
  void onPeerConnected(String peerId) {}

  @override
  void onPeerDisconnected(String peerId) {}

  @override
  void onError(String error) {}

  @override
  void onSpeakingChange(String peerId, bool isSpeaking) {}
}
