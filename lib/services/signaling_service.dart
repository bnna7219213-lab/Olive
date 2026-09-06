import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 连麦信令类型
enum SignalingType {
  // ============ 房间相关 ============
  /// 加入房间
  joinRoom,
  /// 离开房间
  leaveRoom,
  /// 房间信息更新
  roomUpdate,
  /// 用户加入
  userJoined,
  /// 用户离开
  userLeft,

  // ============ 连麦相关 ============
  /// 申请上麦
  requestSpeak,
  /// 取消上麦申请
  cancelSpeakRequest,
  /// 同意上麦
  approveSpeak,
  /// 拒绝上麦
  rejectSpeak,
  /// 下麦
  leaveSeat,
  /// 麦位状态变更
  seatUpdate,

  // ============ 管理相关 ============
  /// 禁言
  muteUser,
  /// 取消禁言
  unmuteUser,
  /// 踢出房间
  kickUser,
  /// 设为管理员
  setAdmin,
  /// 取消管理员
  removeAdmin,

  // ============ WebRTC 相关 ============
  /// 发起连麦（WebRTC Offer）
  offer,
  /// 响应连麦（WebRTC Answer）
  answer,
  /// 交换 ICE Candidate
  iceCandidate,
  /// 断开连麦
  hangUp,

  // ============ 消息相关 ============
  /// 聊天消息
  chatMessage,
  /// 弹幕消息
  danmakuMessage,
  /// 礼物消息
  giftMessage,
}

/// 信令消息
class SignalingMessage {
  final SignalingType type;
  final String? roomId;
  final String? fromUserId;
  final String? toUserId;
  final dynamic data;
  final DateTime timestamp;

  SignalingMessage({
    required this.type,
    this.roomId,
    this.fromUserId,
    this.toUserId,
    this.data,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'roomId': roomId,
    'fromUserId': fromUserId,
    'toUserId': toUserId,
    'data': data,
    'timestamp': timestamp.toIso8601String(),
  };

  factory SignalingMessage.fromJson(Map<String, dynamic> json) {
    return SignalingMessage(
      type: SignalingType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => SignalingType.chatMessage,
      ),
      roomId: json['roomId'] as String?,
      fromUserId: json['fromUserId'] as String?,
      toUserId: json['toUserId'] as String?,
      data: json['data'],
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
    );
  }
}

/// 信令服务 - 处理所有 WebSocket 通信
class SignalingService {
  WebSocketChannel? _channel;

  final _messageController = StreamController<SignalingMessage>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();

  Stream<SignalingMessage> get messageStream => _messageController.stream;
  Stream<bool> get connectionStream => _connectionController.stream;

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  SignalingService();

  /// 连接到信令服务器
  Future<bool> connect(String serverUrl, {String? token}) async {
    try {
      final uri = Uri.parse(serverUrl);
      _channel = WebSocketChannel.connect(uri);

      await _channel!.ready;

      _isConnected = true;
      _connectionController.add(true);

      _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDone,
      );

      // 认证
      if (token != null) {
        send(SignalingType.joinRoom, data: {'token': token});
      }

      return true;
    } catch (e) {
      print('SignalingService connect error: $e');
      _isConnected = false;
      _connectionController.add(false);
      return false;
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final data = jsonDecode(message as String);
      final signalingMessage = SignalingMessage.fromJson(data);
      _messageController.add(signalingMessage);
    } catch (e) {
      print('SignalingService parse error: $e');
    }
  }

  void _handleError(dynamic error) {
    print('SignalingService error: $error');
    _isConnected = false;
    _connectionController.add(false);
  }

  void _handleDone() {
    print('SignalingService connection closed');
    _isConnected = false;
    _connectionController.add(false);
  }

  /// 发送信令消息
  void send(SignalingType type, {
    String? roomId,
    String? toUserId,
    dynamic data,
  }) {
    if (_channel == null || !_isConnected) {
      print('SignalingService not connected');
      return;
    }

    final message = SignalingMessage(
      type: type,
      roomId: roomId,
      fromUserId: data?['userId'],
      toUserId: toUserId,
      data: data,
    );

    _channel!.sink.add(jsonEncode(message.toJson()));
  }

  /// 加入房间
  void joinRoom(String roomId, String userId, String userName, {String? password}) {
    send(SignalingType.joinRoom,
      roomId: roomId,
      data: {
        'userId': userId,
        'userName': userName,
        'password': password,
      },
    );
  }

  /// 离开房间
  void leaveRoom(String roomId, String userId) {
    send(SignalingType.leaveRoom,
      roomId: roomId,
      data: {'userId': userId},
    );
  }

  /// 申请上麦
  void requestSpeak(String roomId, String oderId, int seatIndex) {
    send(SignalingType.requestSpeak,
      roomId: roomId,
      data: {
        'userId': oderId,
        'seatIndex': seatIndex,
      },
    );
  }

  /// 同意上麦
  void approveSpeak(String roomId, String ownerId, String targetUserId, int seatIndex) {
    send(SignalingType.approveSpeak,
      roomId: roomId,
      toUserId: targetUserId,
      data: {
        'userId': ownerId,
        'targetUserId': targetUserId,
        'seatIndex': seatIndex,
      },
    );
  }

  /// 拒绝上麦
  void rejectSpeak(String roomId, String ownerId, String targetUserId, {String? reason}) {
    send(SignalingType.rejectSpeak,
      roomId: roomId,
      toUserId: targetUserId,
      data: {
        'userId': ownerId,
        'targetUserId': targetUserId,
        'reason': reason,
      },
    );
  }

  /// 下麦
  void leaveSeat(String roomId, String userId, int seatIndex) {
    send(SignalingType.leaveSeat,
      roomId: roomId,
      data: {
        'userId': userId,
        'seatIndex': seatIndex,
      },
    );
  }

  /// 禁言用户
  void muteUser(String roomId, String ownerId, String targetUserId) {
    send(SignalingType.muteUser,
      roomId: roomId,
      toUserId: targetUserId,
      data: {
        'userId': ownerId,
        'targetUserId': targetUserId,
      },
    );
  }

  /// 踢出房间
  void kickUser(String roomId, String ownerId, String targetUserId) {
    send(SignalingType.kickUser,
      roomId: roomId,
      toUserId: targetUserId,
      data: {
        'userId': ownerId,
        'targetUserId': targetUserId,
      },
    );
  }

  /// 发送 WebRTC Offer
  void sendOffer(String roomId, String fromUserId, String toUserId, String sdp) {
    send(SignalingType.offer,
      roomId: roomId,
      toUserId: toUserId,
      data: {
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'sdp': sdp,
      },
    );
  }

  /// 发送 WebRTC Answer
  void sendAnswer(String roomId, String fromUserId, String toUserId, String sdp) {
    send(SignalingType.answer,
      roomId: roomId,
      toUserId: toUserId,
      data: {
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'sdp': sdp,
      },
    );
  }

  /// 发送 ICE Candidate
  void sendIceCandidate(String roomId, String fromUserId, String toUserId, Map<String, dynamic> candidate) {
    send(SignalingType.iceCandidate,
      roomId: roomId,
      toUserId: toUserId,
      data: {
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'candidate': candidate,
      },
    );
  }

  /// 发送聊天消息
  void sendChatMessage(String roomId, String senderId, String senderName, String content) {
    send(SignalingType.chatMessage,
      roomId: roomId,
      data: {
        'senderId': senderId,
        'senderName': senderName,
        'content': content,
      },
    );
  }

  /// 断开连接
  void disconnect() {
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
  }

  /// 释放资源
  void dispose() {
    disconnect();
    _messageController.close();
    _connectionController.close();
  }
}
