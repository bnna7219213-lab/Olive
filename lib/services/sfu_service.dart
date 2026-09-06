import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:demo/config/server_config.dart';

/// SFU服务 - 多人连麦SFU架构
/// 
/// 基于SRS 5.0的SFU功能实现
/// SFU (Selective Forwarding Unit) 用于高效处理多人视频连麦
class SFUService {
  
  // WebRTC连接管理
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, MediaStream> _remoteStreams = {};
  
  // 本地流
  MediaStream? _localStream;
  
  // 信令服务引用
  final SFUSignalingDelegate? signalingDelegate;
  
  // 状态回调
  Function(MediaStream stream, String userId)? onRemoteStream;
  Function(String userId)? onRemoteStreamRemoved;
  Function(String userId, RTCPeerConnectionState state)? onConnectionStateChanged;
  Function(String error)? onError;
  Function()? onJoined;
  Function()? onLeft;
  
  // 配置
  final SFUConfiguration _config;
  
  // 状态
  bool _isJoined = false;
  String? _currentRoomId;
  String? _currentUserId;
  
  SFUService({
    SFUSignalingDelegate? signalingDelegate,
    SFUConfiguration? config,
  })  : signalingDelegate = signalingDelegate,
        _config = config ?? const SFUConfiguration();
  
  /// 是否已加入房间
  bool get isJoined => _isJoined;
  
  /// 当前房间ID
  String? get currentRoomId => _currentRoomId;
  
  /// 当前用户ID
  String? get currentUserId => _currentUserId;
  
  /// 远程用户列表
  List<String> get remoteUserIds => _remoteStreams.keys.toList();
  
  /// 获取远程流
  MediaStream? getRemoteStream(String userId) => _remoteStreams[userId];
  
  /// 获取远程流列表
  Map<String, MediaStream> get remoteStreams => Map.unmodifiable(_remoteStreams);
  
  /// 加入SFU房间
  Future<bool> joinRoom({
    required String roomId,
    required String userId,
    required MediaStream localStream,
    Map<String, dynamic>? metadata,
  }) async {
    if (_isJoined) {
      await leaveRoom();
    }
    
    try {
      _localStream = localStream;
      _currentRoomId = roomId;
      _currentUserId = userId;
      
      // 1. 通过信令服务加入房间
      if (signalingDelegate != null) {
        final joined = await signalingDelegate!.joinRoom(
          roomId: roomId,
          userId: userId,
          metadata: metadata,
        );
        
        if (!joined) {
          throw Exception('加入房间失败');
        }
        
        // 2. 监听信令消息
        signalingDelegate!.messageStream.listen(_handleSignalingMessage);
      }
      
      // 3. 创建本地流并添加到房间
      await _addLocalStreamToRoom();
      
      _isJoined = true;
      onJoined?.call();
      
      debugPrint('SFUService: 加入房间成功 $roomId');
      return true;
    } catch (e) {
      debugPrint('SFUService: 加入房间失败 $e');
      onError?.call('加入房间失败: $e');
      return false;
    }
  }
  
  /// 离开SFU房间
  Future<void> leaveRoom() async {
    if (!_isJoined) return;
    
    // 1. 关闭所有对等连接
    for (final entry in _peerConnections.entries) {
      await _closePeerConnection(entry.key);
    }
    _peerConnections.clear();
    _remoteStreams.clear();
    
    // 2. 通知信令服务离开
    if (signalingDelegate != null && _currentRoomId != null && _currentUserId != null) {
      signalingDelegate!.leaveRoom(
        roomId: _currentRoomId!,
        userId: _currentUserId!,
      );
    }
    
    _localStream = null;
    _currentRoomId = null;
    _currentUserId = null;
    _isJoined = false;
    
    onLeft?.call();
    debugPrint('SFUService: 离开房间');
  }
  
  /// 处理信令消息
  void _handleSignalingMessage(SFUSignalingMessage message) {
    switch (message.type) {
      case SFUMessageType.userJoined:
        _handleUserJoined(message);
        break;
      case SFUMessageType.userLeft:
        _handleUserLeft(message);
        break;
      case SFUMessageType.offer:
        _handleOffer(message);
        break;
      case SFUMessageType.answer:
        _handleAnswer(message);
        break;
      case SFUMessageType.iceCandidate:
        _handleIceCandidate(message);
        break;
    }
  }
  
  /// 处理用户加入
  void _handleUserJoined(SFUSignalingMessage message) async {
    final userId = message.fromUserId;
    if (userId == null) return;
    
    debugPrint('SFUService: 用户加入 $userId');
    
    // 创建对等连接
    await _createPeerConnection(userId);
    
    // 发送Offer
    await _sendOffer(userId);
  }
  
  /// 处理用户离开
  void _handleUserLeft(SFUSignalingMessage message) {
    final userId = message.fromUserId;
    if (userId == null) return;
    
    debugPrint('SFUService: 用户离开 $userId');
    
    _removePeerConnection(userId);
    onRemoteStreamRemoved?.call(userId);
  }
  
  /// 处理Offer
  void _handleOffer(SFUSignalingMessage message) async {
    final userId = message.fromUserId;
    if (userId == null || message.sdp == null) return;
    
    debugPrint('SFUService: 收到Offer from $userId');
    
    // 创建或获取对等连接
    if (!_peerConnections.containsKey(userId)) {
      await _createPeerConnection(userId);
    }
    
    // 设置远程描述
    final pc = _peerConnections[userId];
    if (pc == null) return;
    
    await pc.setRemoteDescription(RTCSessionDescription(message.sdp!, 'offer'));
    
    // 创建Answer
    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);
    
    // 发送Answer
    signalingDelegate?.sendAnswer(
      roomId: _currentRoomId!,
      fromUserId: _currentUserId!,
      toUserId: userId,
      sdp: answer.sdp!,
    );
  }
  
  /// 处理Answer
  void _handleAnswer(SFUSignalingMessage message) async {
    final userId = message.fromUserId;
    if (userId == null || message.sdp == null) return;
    
    debugPrint('SFUService: 收到Answer from $userId');
    
    final pc = _peerConnections[userId];
    if (pc == null) return;
    
    await pc.setRemoteDescription(RTCSessionDescription(message.sdp!, 'answer'));
  }
  
  /// 处理ICE候选
  void _handleIceCandidate(SFUSignalingMessage message) async {
    final userId = message.fromUserId;
    if (userId == null || message.candidate == null) return;
    
    final pc = _peerConnections[userId];
    if (pc == null) return;
    
    final candidate = RTCIceCandidate(
      message.candidate!['candidate'] ?? '',
      message.candidate!['sdpMid'] ?? '',
      message.candidate!['sdpMLineIndex'] ?? 0,
    );
    
    await pc.addCandidate(candidate);
  }
  
  /// 创建对等连接
  Future<RTCPeerConnection> _createPeerConnection(String userId) async {
    if (_peerConnections.containsKey(userId)) {
      return _peerConnections[userId]!;
    }
    
    final pc = await createPeerConnection(_config.toRTCConfiguration(), _config.mediaConstraints);
    
    // 添加本地流
    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        pc.addTrack(track, _localStream!);
      }
      for (final track in _localStream!.getVideoTracks()) {
        pc.addTrack(track, _localStream!);
      }
    }
    
    // 监听ICE连接状态
    pc.onIceConnectionState = (state) {
      debugPrint('SFUService: ICE状态 $userId: $state');
      
      RTCPeerConnectionState pcState;
      switch (state) {
        case RTCIceConnectionState.RTCIceConnectionStateChecking:
          pcState = RTCPeerConnectionState.RTCPeerConnectionStateNew;
          break;
        case RTCIceConnectionState.RTCIceConnectionStateConnected:
        case RTCIceConnectionState.RTCIceConnectionStateCompleted:
          pcState = RTCPeerConnectionState.RTCPeerConnectionStateConnected;
          break;
        case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
          pcState = RTCPeerConnectionState.RTCPeerConnectionStateDisconnected;
          break;
        case RTCIceConnectionState.RTCIceConnectionStateFailed:
        case RTCIceConnectionState.RTCIceConnectionStateClosed:
          pcState = RTCPeerConnectionState.RTCPeerConnectionStateFailed;
          break;
        default:
          pcState = RTCPeerConnectionState.RTCPeerConnectionStateNew;
      }
      
      onConnectionStateChanged?.call(userId, pcState);
    };
    
    // 监听远程流
    pc.onTrack = (event) {
      debugPrint('SFUService: 收到远程轨道 from $userId');
      
      if (event.streams.isNotEmpty) {
        _remoteStreams[userId] = event.streams[0];
        onRemoteStream?.call(event.streams[0], userId);
      }
    };
    
    // 监听ICE候选
    pc.onIceCandidate = (candidate) {
      if (_currentRoomId != null && _currentUserId != null) {
        signalingDelegate?.sendIceCandidate(
          roomId: _currentRoomId!,
          fromUserId: _currentUserId!,
          toUserId: userId,
          candidate: {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        );
      }
    };
    
    _peerConnections[userId] = pc;
    return pc;
  }
  
  /// 关闭对等连接
  Future<void> _closePeerConnection(String userId) async {
    final pc = _peerConnections[userId];
    if (pc != null) {
      await pc.close();
      _peerConnections.remove(userId);
    }
    
    final stream = _remoteStreams[userId];
    if (stream != null) {
      await stream.dispose();
      _remoteStreams.remove(userId);
    }
  }
  
  /// 移除对等连接
  void _removePeerConnection(String userId) {
    _closePeerConnection(userId);
  }
  
  /// 添加本地流到房间
  Future<void> _addLocalStreamToRoom() async {
    if (signalingDelegate != null && _currentRoomId != null && _currentUserId != null) {
      signalingDelegate!.joinRoom(
        roomId: _currentRoomId!,
        userId: _currentUserId!,
        metadata: {
          'hasAudio': _localStream?.getAudioTracks().isNotEmpty ?? false,
          'hasVideo': _localStream?.getVideoTracks().isNotEmpty ?? false,
        },
      );
    }
  }
  
  /// 发送Offer
  Future<void> _sendOffer(String userId) async {
    final pc = _peerConnections[userId];
    if (pc == null) return;
    
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    
    signalingDelegate?.sendOffer(
      roomId: _currentRoomId!,
      fromUserId: _currentUserId!,
      toUserId: userId,
      sdp: offer.sdp!,
    );
  }
  
  /// 切换摄像头
  Future<void> switchCamera() async {
    if (_localStream == null) return;
    
    final videoTrack = _localStream!.getVideoTracks().firstOrNull;
    if (videoTrack != null) {
      await Helper.switchCamera(videoTrack);
    }
  }
  
  /// 切换麦克风
  Future<void> setMicrophoneEnabled(bool enabled) async {
    if (_localStream == null) return;
    
    final audioTrack = _localStream!.getAudioTracks().firstOrNull;
    if (audioTrack != null) {
      audioTrack.enabled = enabled;
    }
  }
  
  /// 切换摄像头
  Future<void> setCameraEnabled(bool enabled) async {
    if (_localStream == null) return;
    
    final videoTrack = _localStream!.getVideoTracks().firstOrNull;
    if (videoTrack != null) {
      videoTrack.enabled = enabled;
    }
  }
  
  /// 销毁服务
  Future<void> dispose() async {
    await leaveRoom();
    debugPrint('SFUService 已销毁');
  }
}

/// SFU配置
class SFUConfiguration {
  final List<Map<String, dynamic>> iceServers;
  final Map<String, dynamic> mediaConstraints;
  final bool trickleIce;

  const SFUConfiguration({
    this.iceServers = const [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
    this.mediaConstraints = const {
      'mandatory': {
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': true,
      },
      'optional': [
        {'googEchoCancellation': true},
        {'googAutoGainControl': true},
        {'googNoiseSuppression': true},
      ],
    },
    this.trickleIce = true,
  });

  /// 从 ServerConfig 构建 SFU 配置
  factory SFUConfiguration.fromServerConfig() {
    return SFUConfiguration(
      iceServers: [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        // 生产环境可添加 TURN 服务器
        // {'urls': 'turn:turn.your-server.com:3478', 'username': 'user', 'credential': 'pass'},
      ],
    );
  }
  
  Map<String, dynamic> toRTCConfiguration() {
    return {
      'iceServers': iceServers,
      'iceCandidatePoolSize': 10,
      'sdpSemantics': 'unified-plan',
    };
  }
}

/// SFU信令消息类型
enum SFUMessageType {
  userJoined,
  userLeft,
  offer,
  answer,
  iceCandidate,
}

/// SFU信令消息
class SFUSignalingMessage {
  final SFUMessageType type;
  final String? roomId;
  final String? fromUserId;
  final String? toUserId;
  final String? sdp;
  final Map<String, dynamic>? candidate;
  final Map<String, dynamic>? metadata;
  
  const SFUSignalingMessage({
    required this.type,
    this.roomId,
    this.fromUserId,
    this.toUserId,
    this.sdp,
    this.candidate,
    this.metadata,
  });
  
  factory SFUSignalingMessage.fromJson(Map<String, dynamic> json) {
    return SFUSignalingMessage(
      type: SFUMessageType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => SFUMessageType.userJoined,
      ),
      roomId: json['roomId'] as String?,
      fromUserId: json['fromUserId'] as String?,
      toUserId: json['toUserId'] as String?,
      sdp: json['sdp'] as String?,
      candidate: json['candidate'] as Map<String, dynamic>?,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }
  
  Map<String, dynamic> toJson() => {
    'type': type.name,
    'roomId': roomId,
    'fromUserId': fromUserId,
    'toUserId': toUserId,
    'sdp': sdp,
    'candidate': candidate,
    'metadata': metadata,
  };
}

/// SFU信令委托接口
abstract class SFUSignalingDelegate {
  Stream<SFUSignalingMessage> get messageStream;
  
  Future<bool> joinRoom({
    required String roomId,
    required String userId,
    Map<String, dynamic>? metadata,
  });
  
  void leaveRoom({
    required String roomId,
    required String userId,
  });
  
  void sendOffer({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required String sdp,
  });
  
  void sendAnswer({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required String sdp,
  });
  
  void sendIceCandidate({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required Map<String, dynamic> candidate,
  });
}

/// 默认SFU信令委托实现（使用WebSocket）
/// 通过 WebSocket 连接后端信令服务器，实现真实的 SFU 信令交换
class DefaultSFUSignalingDelegate implements SFUSignalingDelegate {
  String serverUrl;
  final String? token;

  WebSocketChannel? _channel;
  final _messageController = StreamController<SFUSignalingMessage>.broadcast();
  bool _isConnected = false;
  String? _currentRoomId;
  String? _currentUserId;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;

  DefaultSFUSignalingDelegate({
    String? serverUrl,
    this.token,
  }) : serverUrl = serverUrl ?? ServerConfig.signalingUrl;

  /// 构建 WebSocket URL
  static String buildSignalingUrl({required String roomId, String? token}) {
    final base = ServerConfig.signalingUrl;
    final uri = Uri.parse(base);
    final params = <String, String>{};
    if (token != null) params['token'] = token;
    return uri.replace(
      pathSegments: [...uri.pathSegments, 'room', roomId],
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  @override
  Stream<SFUSignalingMessage> get messageStream => _messageController.stream;

  bool get isConnected => _isConnected;

  /// 连接 WebSocket 服务器
  Future<bool> connect() async {
    try {
      final uri = Uri.parse(serverUrl);
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;
      _isConnected = true;

      // 监听消息
      _channel!.stream.listen(
        _handleMessage,
        onError: (error) {
          debugPrint('SFU WebSocket error: $error');
          _isConnected = false;
          _scheduleReconnect();
        },
        onDone: () {
          debugPrint('SFU WebSocket closed');
          _isConnected = false;
          // 非主动断开时自动重连
          if (_currentRoomId != null) {
            _scheduleReconnect();
          }
        },
      );

      debugPrint('SFU WebSocket 已连接: $serverUrl');
      return true;
    } catch (e) {
      debugPrint('SFU WebSocket 连接失败: $e');
      return false;
    }
  }

  /// 处理收到的消息
  void _handleMessage(dynamic message) {
    try {
      final data = jsonDecode(message as String) as Map<String, dynamic>;
      final sfuMessage = SFUSignalingMessage.fromJson(data);
      _messageController.add(sfuMessage);
    } catch (e) {
      debugPrint('SFU 消息解析失败: $e');
    }
  }

  /// 自动重连
  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      debugPrint('SFU WebSocket 达到最大重连次数: $_maxReconnectAttempts');
      return;
    }

    _reconnectTimer?.cancel();
    // 指数退避: 1s, 2s, 4s, 8s, 16s
    final delay = Duration(seconds: 1 << _reconnectAttempts);
    _reconnectAttempts++;

    debugPrint('SFU WebSocket 将在 ${delay.inSeconds}s 后重连 (第 $_reconnectAttempts 次)');

    _reconnectTimer = Timer(delay, () async {
      if (_currentRoomId != null && _currentUserId != null) {
        debugPrint('SFU WebSocket 尝试重连...');
        final success = await connect();
        if (success) {
          _reconnectAttempts = 0;
          // 重连后重新加入房间
          _sendMessage(SFUSignalingMessage(
            type: SFUMessageType.userJoined,
            roomId: _currentRoomId,
            fromUserId: _currentUserId,
          ));
        }
      }
    });
  }

  @override
  Future<bool> joinRoom({
    required String roomId,
    required String userId,
    Map<String, dynamic>? metadata,
  }) async {
    // 如果未连接，先连接
    if (!_isConnected) {
      final connected = await connect();
      if (!connected) return false;
    }

    _currentRoomId = roomId;
    _currentUserId = userId;

    // 发送加入房间消息
    _sendMessage(SFUSignalingMessage(
      type: SFUMessageType.userJoined,
      roomId: roomId,
      fromUserId: userId,
      metadata: metadata,
    ));

    debugPrint('SFU 加入房间: $roomId (userId=$userId)');
    return true;
  }

  @override
  void leaveRoom({
    required String roomId,
    required String userId,
  }) {
    _sendMessage(SFUSignalingMessage(
      type: SFUMessageType.userLeft,
      roomId: roomId,
      fromUserId: userId,
    ));

    _currentRoomId = null;
    _currentUserId = null;

    debugPrint('SFU 离开房间: $roomId');
  }

  @override
  void sendOffer({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required String sdp,
  }) {
    _sendMessage(SFUSignalingMessage(
      type: SFUMessageType.offer,
      roomId: roomId,
      fromUserId: fromUserId,
      toUserId: toUserId,
      sdp: sdp,
    ));
  }

  @override
  void sendAnswer({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required String sdp,
  }) {
    _sendMessage(SFUSignalingMessage(
      type: SFUMessageType.answer,
      roomId: roomId,
      fromUserId: fromUserId,
      toUserId: toUserId,
      sdp: sdp,
    ));
  }

  @override
  void sendIceCandidate({
    required String roomId,
    required String fromUserId,
    required String toUserId,
    required Map<String, dynamic> candidate,
  }) {
    _sendMessage(SFUSignalingMessage(
      type: SFUMessageType.iceCandidate,
      roomId: roomId,
      fromUserId: fromUserId,
      toUserId: toUserId,
      candidate: candidate,
    ));
  }

  /// 通过 WebSocket 发送消息
  void _sendMessage(SFUSignalingMessage message) {
    if (_channel == null || !_isConnected) {
      debugPrint('SFU WebSocket 未连接，无法发送消息: ${message.type.name}');
      return;
    }

    try {
      final jsonStr = jsonEncode(message.toJson());
      _channel!.sink.add(jsonStr);
      debugPrint('SFU 信令发送: ${message.type.name} -> ${message.toUserId}');
    } catch (e) {
      debugPrint('SFU 消息发送失败: $e');
    }
  }

  /// 断开连接
  void disconnect() {
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
    _currentRoomId = null;
    _currentUserId = null;
  }

  /// 释放资源
  void dispose() {
    disconnect();
    _messageController.close();
    _reconnectTimer?.cancel();
  }
}
