/// 游戏直播推流服务 - WebRTC + WHIP 低延迟方案
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:dio/dio.dart';
import '../config/server_config.dart';
import '../core/api_config.dart';
import '../core/auth_storage.dart';
import 'screen_capture_service.dart';
import 'whip_service.dart';

enum GameStreamState { disconnected, connecting, streamActive, reconnecting, error }
enum StreamMode { webrtc, rtmp }

class GameStreamService {
  RTCPeerConnection? _peerConnection;
  MediaStream? _screenStream;
  MediaStreamTrack? _videoTrack;
  MediaStreamTrack? _audioTrack;

  final WhipService _whipService = WhipService();

  GameStreamState _state = GameStreamState.disconnected;
  StreamMode _mode = StreamMode.webrtc;
  String? _errorMessage;
  String? _roomId;
  String? _backendRoomId;

  bool _shouldReconnect = true;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  Timer? _reconnectTimer;

  final Dio _dio = Dio();
  final AuthStorage _authStorage = AuthStorage();

  // ICE 服务器配置 (Map, flutter_webrtc 0.12.x API)
  List<Map<String, dynamic>> get _iceServers => [
    {'urls': 'stun:stun.l.google.com:19302'},
  ];

  Function(StreamMode mode)? onStreamStarted;
  Function()? onStreamStopped;
  Function(String error)? onError;
  Function(GameStreamState state, StreamMode mode)? onStateChanged;

  GameStreamState get state => _state;
  StreamMode get mode => _mode;
  String? get errorMessage => _errorMessage;
  String? get roomId => _roomId;
  MediaStream? get screenStream => _screenStream;
  bool get isStreaming => _state == GameStreamState.streamActive;

  Future<bool> startStream({
    required String roomId,
    int width = 1280, int height = 720,
    int frameRate = 30, int bitrate = 2500000,
  }) async {
    _roomId = roomId;
    _shouldReconnect = true;
    _reconnectAttempts = 0;
    _setState(GameStreamState.connecting);

    try {
      if (Platform.isAndroid) {
        return await _startAndroidWebRTC(roomId, width, height, frameRate, bitrate);
      } else if (Platform.isIOS) {
        return await _startIOSStream(roomId, width, height, frameRate, bitrate);
      } else {
        throw UnsupportedError('不支持当前平台');
      }
    } catch (e) {
      _errorMessage = e.toString();
      _setState(GameStreamState.error);
      onError?.call(_errorMessage!);
      return false;
    }
  }

  // ========== Android: WebRTC + WHIP ==========

  Future<bool> _startAndroidWebRTC(String roomId, int w, int h, int fps, int bps) async {
    _mode = StreamMode.webrtc;
    final constraints = <String, dynamic>{
      'audio': true,
      'video': {
        'mandatory': {
          'chromeMediaSource': 'screen',
          'minWidth': w.toString(), 'minHeight': h.toString(),
          'minFrameRate': fps.toString(), 'maxFrameRate': fps.toString(),
        },
      },
    };
    _screenStream = await navigator.mediaDevices.getUserMedia(constraints);
    if (_screenStream == null) throw Exception('无法获取屏幕采集');
    _videoTrack = _screenStream!.getVideoTracks().firstOrNull;
    _audioTrack = _screenStream!.getAudioTracks().firstOrNull;
    if (_videoTrack == null) throw Exception('无法获取视频轨道');

    await _setupPeerConnection();
    final ok = await _publishViaWHIP(roomId);
    if (ok) await _createBackendRoom(roomId);
    return ok;
  }

  // ========== iOS: WebRTC优先, RTMP回退 ==========

  Future<bool> _startIOSStream(String roomId, int w, int h, int fps, int bps) async {
    try {
      _mode = StreamMode.webrtc;
      final constraints = <String, dynamic>{
        'audio': true,
        'video': { 'mandatory': { 'minWidth': w, 'minHeight': h, 'minFrameRate': fps } },
      };
      _screenStream = await navigator.mediaDevices.getUserMedia(constraints);
      _videoTrack = _screenStream?.getVideoTracks().firstOrNull;
      if (_videoTrack == null) throw Exception('iOS屏幕采集不可用');
      await _setupPeerConnection();
      await _publishViaWHIP(roomId);
      await _createBackendRoom(roomId);
      return true;
    } catch (e) {
      debugPrint('[GameStream] iOS WebRTC不可用, 回退RTMP: $e');
      _mode = StreamMode.rtmp;
      await ScreenCaptureService()
        ..initialize()
        ..startStreaming(rtmpUrl: ServerConfig.rtmpUrl(app: 'live', stream: roomId));
      _setState(GameStreamState.streamActive);
      onStreamStarted?.call(_mode);
      await _createBackendRoom(roomId);
      return true;
    }
  }

  // ========== WebRTC PeerConnection ==========

  Future<void> _setupPeerConnection() async {
    _peerConnection = await createPeerConnection({
      'iceServers': _iceServers,
      'iceCandidatePoolSize': 10,
      'sdpSemantics': 'unified-plan',
    }, {
      'mandatory': {},
      'optional': [],
    });

    if (_videoTrack != null) _peerConnection!.addTrack(_videoTrack!, _screenStream!);
    if (_audioTrack != null) _peerConnection!.addTrack(_audioTrack!, _screenStream!);
    _peerConnection!.onIceConnectionState = _onIceConnectionState;
  }

  void _onIceConnectionState(RTCIceConnectionState state) {
    if (state == RTCIceConnectionState.RTCIceConnectionStateConnected) {
      _setState(GameStreamState.streamActive);
      _reconnectAttempts = 0;
    } else if (state == RTCIceConnectionState.RTCIceConnectionStateDisconnected ||
               state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
      if (_shouldReconnect) _attemptReconnect();
      else { _setState(GameStreamState.disconnected); onStreamStopped?.call(); }
    }
  }

  // ========== WHIP ==========

  Future<bool> _publishViaWHIP(String roomId) async {
    final offer = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(offer);

    final url = ServerConfig.whipUrl(app: 'live', stream: roomId);
    final sdp = offer.sdp;
    if (sdp == null) throw Exception('Offer SDP 为空');
    final result = await _whipService.publish(url: url, offerSdp: sdp);
    if (!result.success || result.answerSdp == null) {
      throw Exception(result.error ?? 'WHIP连接失败');
    }
    await _peerConnection!.setRemoteDescription(RTCSessionDescription(result.answerSdp!, 'answer'));
    _setState(GameStreamState.streamActive);
    onStreamStarted?.call(_mode);
    return true;
  }

  // ========== 断线重连 ==========

  void _attemptReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      _setState(GameStreamState.error);
      onError?.call('重连失败，已达最大尝试次数');
      return;
    }
    _reconnectAttempts++;
    final delay = Duration(seconds: _reconnectAttempts * 2);
    _setState(GameStreamState.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () async {
      if (!_shouldReconnect) return;
      try {
        final offer = await _peerConnection!.createOffer();
        await _peerConnection!.setLocalDescription(offer);
        final sdp = offer.sdp;
        if (sdp == null) { _attemptReconnect(); return; }
        final result = await _whipService.publish(
          url: ServerConfig.whipUrl(app: 'live', stream: _roomId!),
          offerSdp: sdp,
        );
        if (result.success && result.answerSdp != null) {
          await _peerConnection!.setRemoteDescription(RTCSessionDescription(result.answerSdp!, 'answer'));
          _reconnectAttempts = 0;
          _setState(GameStreamState.streamActive);
        } else {
          _attemptReconnect();
        }
      } catch (_) { _attemptReconnect(); }
    });
  }

  // ========== 后端房间创建 ==========

  Future<void> _createBackendRoom(String roomId) async {
    try {
      final token = await _authStorage.getAccessToken();
      if (token == null) return;
      final resp = await _dio.post(
        '${ApiConfig.baseUrl}/rooms',
        data: {
          'name': '游戏直播 - $roomId',
          'streamMode': _mode == StreamMode.webrtc ? 'WEBRTC' : 'RTMP',
          'streamId': roomId,
          'visibilityLevel': 'PUBLIC',
        },
        options: Options(headers: { 'Authorization': 'Bearer $token', 'Content-Type': 'application/json' }),
      );
      if (resp.statusCode == 200 && resp.data is Map) {
        final d = resp.data as Map;
        if (d['data'] is Map) _backendRoomId = (d['data'] as Map)['roomId']?.toString();
      }
    } catch (_) {}
  }

  // ========== 停止 ==========

  Future<void> stopStream() async {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    if (_mode == StreamMode.rtmp) {
      try { await ScreenCaptureService().stopStreaming(); } catch (_) {}
    }
    await _whipService.unpublish();
    try { await _peerConnection?.close(); } catch (_) {}
    _peerConnection = null;
    try { await _screenStream?.dispose(); } catch (_) {}
    _screenStream = null; _videoTrack = null; _audioTrack = null;
    _setState(GameStreamState.disconnected);
    onStreamStopped?.call();
  }

  void _setState(GameStreamState s) { _state = s; onStateChanged?.call(s, _mode); }

  Future<void> dispose() async {
    await stopStream();
    _whipService.onError = _whipService.onConnected = _whipService.onDisconnected = null;
  }
}
