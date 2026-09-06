import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room_model.dart';
import '../models/user_model.dart';
import '../models/chat_model.dart';
import '../models/live_type.dart';
import '../services/auth_service.dart';
import '../services/room_service.dart';
import '../services/signaling_service.dart';
import '../services/webrtc_service.dart';
import '../services/background_service.dart';
import '../services/mixing_service.dart';
import '../services/sfu_service.dart';
import '../services/game_capture_service.dart';
import '../config/server_config.dart';

// ============ 服务 Provider ============

final authServiceProvider = Provider<AuthService>((ref) {
  final service = AuthService();
  ref.onDispose(() => service.dispose());
  return service;
});

final roomServiceProvider = Provider<RoomService>((ref) {
  final service = RoomService();
  ref.onDispose(() => service.dispose());
  return service;
});

final signalingServiceProvider = Provider<SignalingService>((ref) {
  final service = SignalingService();
  ref.onDispose(() => service.dispose());
  return service;
});

final mixingServiceProvider = Provider<MixingService>((ref) {
  final service = MixingService();
  ref.onDispose(() => service.dispose());
  return service;
});

final sfuServiceProvider = Provider<SFUService>((ref) {
  final signalingDelegate = DefaultSFUSignalingDelegate();
  final config = SFUConfiguration.fromServerConfig();
  final service = SFUService(
    signalingDelegate: signalingDelegate,
    config: config,
  );
  ref.onDispose(() => service.dispose());
  return service;
});

// ============ 认证状态 ============

/// 认证状态
class AuthState {
  final bool isLoading;
  final bool isLoggedIn;
  final User? user;
  final String? error;

  const AuthState({
    this.isLoading = false,
    this.isLoggedIn = false,
    this.user,
    this.error,
  });

  AuthState copyWith({
    bool? isLoading,
    bool? isLoggedIn,
    User? user,
    String? error,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      user: user ?? this.user,
      error: error,
    );
  }
}

/// 认证状态管理
class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;

  AuthNotifier(this._authService) : super(const AuthState());

  Future<void> init() async {
    await _authService.init();
    if (_authService.isLoggedIn) {
      state = AuthState(
        isLoggedIn: true,
        user: _authService.currentUser,
      );
    }
  }

  Future<bool> login(String account, String password) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _authService.login(
        LoginRequest(account: account, password: password),
      );

      state = AuthState(
        isLoggedIn: true,
        user: response.user,
      );

      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
    required String gender,
    String? nickname,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _authService.register(
        RegisterRequest(
          username: username,
          email: email,
          password: password,
          gender: gender,
          nickname: nickname,
        ),
      );

      state = AuthState(
        isLoggedIn: true,
        user: response.user,
      );

      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    state = const AuthState();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authServiceProvider));
});

// ============ 房间状态 ============

/// 房间完整状态
class RoomState {
  final bool isLoading;
  final Room? currentRoom;
  final String? currentUserId;
  final RoomRole? myRole;
  final int? mySeatIndex;
  final bool isMuted;
  final bool isPublishing;
  final bool isConnected;
  final LiveMode liveMode;
  final String? error;

  const RoomState({
    this.isLoading = false,
    this.currentRoom,
    this.currentUserId,
    this.myRole,
    this.mySeatIndex,
    this.isMuted = true,
    this.isPublishing = false,
    this.isConnected = false,
    this.liveMode = LiveMode.voice,
    this.error,
  });

  bool get isOwner => myRole == RoomRole.owner;
  bool get isSpeaker => myRole == RoomRole.speaker || isOwner;
  bool get isAudience => myRole == RoomRole.audience;
  bool get isOnSeat => mySeatIndex != null;
  bool get canSpeak => isOnSeat && !isMuted;
  bool get isVideoMode => liveMode == LiveMode.video;
  bool get isVoiceMode => liveMode == LiveMode.voice;

  RoomState copyWith({
    bool? isLoading,
    Room? currentRoom,
    String? currentUserId,
    RoomRole? myRole,
    int? mySeatIndex,
    bool? isMuted,
    bool? isPublishing,
    bool? isConnected,
    LiveMode? liveMode,
    String? error,
    bool clearRoom = false,
    bool clearSeat = false,
  }) {
    return RoomState(
      isLoading: isLoading ?? this.isLoading,
      currentRoom: clearRoom ? null : (currentRoom ?? this.currentRoom),
      currentUserId: currentUserId ?? this.currentUserId,
      myRole: myRole ?? this.myRole,
      mySeatIndex: clearSeat ? null : (mySeatIndex ?? this.mySeatIndex),
      isMuted: isMuted ?? this.isMuted,
      isPublishing: isPublishing ?? this.isPublishing,
      isConnected: isConnected ?? this.isConnected,
      liveMode: liveMode ?? this.liveMode,
      error: error,
    );
  }
}

/// 房间状态管理
class RoomNotifier extends StateNotifier<RoomState> {
  final Ref ref;

  RoomNotifier(this.ref) : super(const RoomState()) {
    _initSignaling();
  }

  SignalingService? _signaling;
  StreamSubscription? _signalingSub;
  WebRTCService? _webrtc;

  void _initSignaling() {
    _signaling = ref.read(signalingServiceProvider);
    _signalingSub = _signaling!.messageStream.listen(_handleSignaling);
    _signaling!.connectionStream.listen((connected) {
      state = state.copyWith(isConnected: connected);
    });
  }

  /// 创建房间
  Future<Room?> createRoom(CreateRoomRequest request, {LiveMode mode = LiveMode.voice}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final roomService = ref.read(roomServiceProvider);
      final authState = ref.read(authProvider);

      final result = await roomService.createRoom(request);

      if (result != null) {
        // 自动加入房间，携带模式信息
        await _joinRoomInternal(
          result.room.id,
          authState.user!.id,
          authState.user!.name,
          mode: mode,
        );

        return result.room;
      }

      state = state.copyWith(isLoading: false, error: '创建房间失败');
      return null;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return null;
    }
  }

  /// 加入房间
  Future<bool> joinRoom(String roomId, {String? password, LiveMode mode = LiveMode.voice}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final authState = ref.read(authProvider);
      if (!authState.isLoggedIn) {
        state = state.copyWith(isLoading: false, error: '请先登录');
        return false;
      }

      // 加入房间
      await _joinRoomInternal(
        roomId,
        authState.user!.id,
        authState.user!.name,
        password: password,
        mode: mode,
      );

      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> _joinRoomInternal(
    String roomId,
    String userId,
    String userName, {
    String? password,
    LiveMode mode = LiveMode.voice,
  }) async {
    // 启动后台保活服务
    await BackgroundService.start();

    // 连接信令服务器 - 使用 ServerConfig 中的真实地址
    final signalingUrl = '${ServerConfig.signalingUrl}/room/$roomId';
    final token = ref.read(authProvider).user?.id;
    await _signaling!.connect(signalingUrl, token: token);

    // 发送加入房间信令
    _signaling!.joinRoom(roomId, userId, userName, password: password);

    // 语音模式初始化 WebRTC（视频模式在 VideoLiveView 中单独初始化）
    if (mode == LiveMode.voice) {
      _webrtc = WebRTCService();
      await _webrtc!.createLocalStream();
    }

    state = state.copyWith(
      isLoading: false,
      liveMode: mode,
      currentRoom: Room(id: roomId, name: '', ownerId: userId, ownerName: userName, createdAt: DateTime.now()),
      currentUserId: userId,
      myRole: RoomRole.owner, // 默认自己为房主（实际由服务端返回）
      isConnected: true,
    );
  }

  /// 离开房间
  Future<void> leaveRoom() async {
    // 停止后台保活服务
    await BackgroundService.stop();

    final roomId = state.currentRoom?.id;
    final userId = state.currentUserId;

    if (roomId != null && userId != null) {
      _signaling?.leaveRoom(roomId, userId);
    }

    _signaling?.disconnect();
    await _webrtc?.dispose();

    state = const RoomState();
  }

  /// 申请上麦
  Future<void> requestSpeak(int seatIndex) async {
    if (state.currentRoom == null) return;

    _signaling?.requestSpeak(
      state.currentRoom!.id,
      state.currentUserId!,
      seatIndex,
    );
  }

  /// 同意上麦（房主操作）
  Future<void> approveSpeak(String targetUserId, int seatIndex) async {
    if (state.currentRoom == null || !state.isOwner) return;

    _signaling?.approveSpeak(
      state.currentRoom!.id,
      state.currentUserId!,
      targetUserId,
      seatIndex,
    );
  }

  /// 播放房间音效并同步给原生混音层
  Future<void> playRoomSfx(String assetPath) async {
    final mixing = ref.read(mixingServiceProvider);
    await mixing.playSfx(assetPath);
    // 可以在这里通过信令同步给其他连麦者（可选）
  }

  /// 调整混音比例
  Future<void> updateMixVolumes({
    required double mic,
    required double game,
    required double sfx,
  }) async {
    final mixing = ref.read(mixingServiceProvider);
    await mixing.setMixVolumes(micVolume: mic, gameVolume: game, sfxVolume: sfx);
  }

  /// 拒绝上麦（房主操作）
  Future<void> rejectSpeak(String targetUserId, {String? reason}) async {
    if (state.currentRoom == null || !state.isOwner) return;

    _signaling?.rejectSpeak(
      state.currentRoom!.id,
      state.currentUserId!,
      targetUserId,
      reason: reason,
    );
  }

  /// 下麦
  Future<void> leaveSeat() async {
    if (state.currentRoom == null || state.mySeatIndex == null) return;

    _signaling?.leaveSeat(
      state.currentRoom!.id,
      state.currentUserId!,
      state.mySeatIndex!,
    );

    state = state.copyWith(clearSeat: true);
  }

  /// 切换静音
  void toggleMute() {
    _webrtc?.toggleMute();
    state = state.copyWith(isMuted: !state.isMuted);
  }

  /// 禁言用户（房主操作）
  Future<void> muteUser(String targetUserId) async {
    if (state.currentRoom == null || !state.isOwner) return;

    _signaling?.muteUser(
      state.currentRoom!.id,
      state.currentUserId!,
      targetUserId,
    );
  }

  /// 踢出用户（房主操作）
  Future<void> kickUser(String targetUserId) async {
    if (state.currentRoom == null || !state.isOwner) return;

    _signaling?.kickUser(
      state.currentRoom!.id,
      state.currentUserId!,
      targetUserId,
    );
  }

  /// 开始推流
  Future<void> startPublishing(String whipUrl) async {
    if (_webrtc == null || state.currentRoom == null) return;

    try {
      // 创建 WebRTC 连接
      final offer = await _webrtc!.createOffer('sfu');

      // 通过信令发送 Offer
      _signaling?.sendOffer(
        state.currentRoom!.id,
        state.currentUserId!,
        'sfu', // 服务端SFU标识
        offer,
      );

      state = state.copyWith(isPublishing: true);
    } catch (e) {
      state = state.copyWith(error: '推流失败: $e');
    }
  }

  /// 处理信令消息
  void _handleSignaling(SignalingMessage msg) {
    switch (msg.type) {
      case SignalingType.roomUpdate:
        _handleRoomUpdate(msg);
        break;
      case SignalingType.userJoined:
        _handleUserJoined(msg);
        break;
      case SignalingType.userLeft:
        _handleUserLeft(msg);
        break;
      case SignalingType.seatUpdate:
        _handleSeatUpdate(msg);
        break;
      case SignalingType.approveSpeak:
        _handleApproveSpeak(msg);
        break;
      case SignalingType.rejectSpeak:
        _handleRejectSpeak(msg);
        break;
      case SignalingType.offer:
        _handleOffer(msg);
        break;
      case SignalingType.answer:
        _handleAnswer(msg);
        break;
      case SignalingType.iceCandidate:
        _handleIceCandidate(msg);
        break;
      default:
        break;
    }
  }

  void _handleRoomUpdate(SignalingMessage msg) {
    // 更新房间信息
  }

  void _handleUserJoined(SignalingMessage msg) {
    // 用户加入处理
  }

  void _handleUserLeft(SignalingMessage msg) {
    // 用户离开处理
  }

  void _handleSeatUpdate(SignalingMessage msg) {
    // 麦位更新
  }

  void _handleApproveSpeak(SignalingMessage msg) {
    final data = msg.data as Map<String, dynamic>?;
    if (data != null) {
      final seatIndex = data['seatIndex'] as int?;
      if (seatIndex != null) {
        state = state.copyWith(
          mySeatIndex: seatIndex,
          myRole: RoomRole.speaker,
        );
      }
    }
  }

  void _handleRejectSpeak(SignalingMessage msg) {
    state = state.copyWith(error: '上麦申请被拒绝');
  }

  void _handleOffer(SignalingMessage msg) async {
    final data = msg.data as Map<String, dynamic>?;
    if (data != null) {
      final sdp = data['sdp'] as String?;
      final fromUserId = data['fromUserId'] as String?;
      if (sdp != null && fromUserId != null) {
        final answer = await _webrtc!.createAnswer(fromUserId, sdp);
        _signaling?.sendAnswer(
          state.currentRoom!.id,
          state.currentUserId!,
          fromUserId,
          answer,
        );
      }
    }
  }

  void _handleAnswer(SignalingMessage msg) async {
    final data = msg.data as Map<String, dynamic>?;
    if (data != null) {
      final sdp = data['sdp'] as String?;
      final fromUserId = data['fromUserId'] as String?;
      if (sdp != null && fromUserId != null) {
        await _webrtc!.handleAnswer(fromUserId, sdp);
      }
    }
  }

  void _handleIceCandidate(SignalingMessage msg) async {
    final data = msg.data as Map<String, dynamic>?;
    if (data != null) {
      final candidate = data['candidate'] as Map<String, dynamic>?;
      final fromUserId = data['fromUserId'] as String?;
      if (candidate != null && fromUserId != null) {
        await _webrtc!.addIceCandidate(fromUserId, candidate);
      }
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  @override
  void dispose() {
    _signalingSub?.cancel();
    super.dispose();
  }
}

final roomProvider = StateNotifierProvider<RoomNotifier, RoomState>((ref) {
  return RoomNotifier(ref);
});

// ============ 聊天状态 ============

class ChatNotifier extends StateNotifier<List<ChatMessage>> {
  final Ref ref;
  StreamSubscription? _signalingSub;

  ChatNotifier(this.ref) : super([]) {
    _initChat();
  }

  void _initChat() {
    final signaling = ref.read(signalingServiceProvider);
    _signalingSub = signaling.messageStream.listen((msg) {
      if (msg.type == SignalingType.chatMessage ||
          msg.type == SignalingType.danmakuMessage ||
          msg.type == SignalingType.giftMessage) {
        _handleMessage(msg);
      }
    });
  }

  void _handleMessage(SignalingMessage msg) {
    final data = msg.data as Map<String, dynamic>?;
    if (data == null) return;

    final currentUserId = ref.read(roomProvider).currentUserId;
    final message = ChatMessage.fromJson(data, currentUserId ?? '');
    state = [...state, message];
  }

  void sendMessage(String content) {
    final roomState = ref.read(roomProvider);
    if (roomState.currentRoom == null) return;

    final authState = ref.read(authProvider);
    if (authState.user == null) return;

    // 添加到本地
    final localMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: MessageType.text,
      senderId: authState.user!.id,
      senderName: authState.user!.name,
      content: content,
      timestamp: DateTime.now(),
      isMe: true,
    );
    state = [...state, localMessage];

    // 发送到服务器
    ref.read(signalingServiceProvider).sendChatMessage(
      roomState.currentRoom!.id,
      authState.user!.id,
      authState.user!.name,
      content,
    );
  }

  void sendEmoji(String emoji) {
    final roomState = ref.read(roomProvider);
    if (roomState.currentRoom == null) return;

    final authState = ref.read(authProvider);
    if (authState.user == null) return;

    // 添加到本地
    final localMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: MessageType.emoji,
      senderId: authState.user!.id,
      senderName: authState.user!.name,
      emoji: emoji,
      timestamp: DateTime.now(),
      isMe: true,
    );
    state = [...state, localMessage];

    // 发送到服务器
    ref.read(signalingServiceProvider).send(
      SignalingType.danmakuMessage,
      roomId: roomState.currentRoom!.id,
      data: {
        'senderId': authState.user!.id,
        'senderName': authState.user!.name,
        'emoji': emoji,
      },
    );
  }

  void clearMessages() {
    state = [];
  }

  @override
  void dispose() {
    _signalingSub?.cancel();
    super.dispose();
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, List<ChatMessage>>((ref) {
  return ChatNotifier(ref);
});

// ============ 房间列表 Provider ============

final roomListProvider = FutureProvider<List<Room>>((ref) async {
  final roomService = ref.watch(roomServiceProvider);
  return await roomService.getRoomList();
});

final hotRoomListProvider = FutureProvider<List<Room>>((ref) async {
  final roomService = ref.watch(roomServiceProvider);
  return await roomService.getHotRooms();
});

// ============ 视频直播 Provider ============

/// 视频直播状态
class VideoLiveState {
  final bool isCameraInitialized;
  final bool isStreaming;
  final bool isMuted;
  final bool isCameraOff;
  final bool isBeautifying;
  final bool isFrontCamera;
  final VideoResolution resolution;
  final int frameRate;
  final double bitrate;
  final String? error;

  const VideoLiveState({
    this.isCameraInitialized = false,
    this.isStreaming = false,
    this.isMuted = false,
    this.isCameraOff = false,
    this.isBeautifying = false,
    this.isFrontCamera = true,
    this.resolution = VideoResolution.hd720,
    this.frameRate = 30,
    this.bitrate = 0,
    this.error,
  });

  VideoLiveState copyWith({
    bool? isCameraInitialized,
    bool? isStreaming,
    bool? isMuted,
    bool? isCameraOff,
    bool? isBeautifying,
    bool? isFrontCamera,
    VideoResolution? resolution,
    int? frameRate,
    double? bitrate,
    String? error,
  }) {
    return VideoLiveState(
      isCameraInitialized: isCameraInitialized ?? this.isCameraInitialized,
      isStreaming: isStreaming ?? this.isStreaming,
      isMuted: isMuted ?? this.isMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      isBeautifying: isBeautifying ?? this.isBeautifying,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      resolution: resolution ?? this.resolution,
      frameRate: frameRate ?? this.frameRate,
      bitrate: bitrate ?? this.bitrate,
      error: error,
    );
  }
}

/// 视频直播状态管理
class VideoLiveNotifier extends StateNotifier<VideoLiveState> {
  VideoLiveNotifier() : super(const VideoLiveState());

  void setCameraInitialized(bool value) {
    state = state.copyWith(isCameraInitialized: value);
  }

  void setStreaming(bool value) {
    state = state.copyWith(isStreaming: value);
  }

  void setMuted(bool value) {
    state = state.copyWith(isMuted: value);
  }

  void setCameraOff(bool value) {
    state = state.copyWith(isCameraOff: value);
  }

  void setBeautifying(bool value) {
    state = state.copyWith(isBeautifying: value);
  }

  void setFrontCamera(bool value) {
    state = state.copyWith(isFrontCamera: value);
  }

  void setResolution(VideoResolution value) {
    state = state.copyWith(resolution: value);
  }

  void setFrameRate(int value) {
    state = state.copyWith(frameRate: value);
  }

  void setBitrate(double value) {
    state = state.copyWith(bitrate: value);
  }

  void setError(String? value) {
    state = state.copyWith(error: value);
  }

  void reset() {
    state = const VideoLiveState();
  }
}

final videoLiveProvider = StateNotifierProvider<VideoLiveNotifier, VideoLiveState>((ref) {
  return VideoLiveNotifier();
});

/// 视频直播配置状态
class VideoLiveConfigState {
  final VideoLiveConfig config;
  final String? streamUrl;
  final StreamProtocol protocol;
  final bool allowConnect;
  final int maxConnectUsers;

  const VideoLiveConfigState({
    required this.config,
    this.streamUrl,
    this.protocol = StreamProtocol.rtmp,
    this.allowConnect = true,
    this.maxConnectUsers = 4,
  });
}

final videoLiveConfigProvider = StateProvider<VideoLiveConfigState?>((ref) => null);

// ============ HLS观众端 Provider ============

/// HLS播放器状态
class HlsPlayerState {
  final bool isInitialized;
  final bool isPlaying;
  final bool isBuffering;
  final bool isLiveStream;
  final Duration position;
  final Duration duration;
  final double volume;
  final String? error;

  const HlsPlayerState({
    this.isInitialized = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isLiveStream = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.error,
  });

  HlsPlayerState copyWith({
    bool? isInitialized,
    bool? isPlaying,
    bool? isBuffering,
    bool? isLiveStream,
    Duration? position,
    Duration? duration,
    double? volume,
    String? error,
  }) {
    return HlsPlayerState(
      isInitialized: isInitialized ?? this.isInitialized,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      isLiveStream: isLiveStream ?? this.isLiveStream,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      error: error,
    );
  }
}

/// HLS播放器状态管理
class HlsPlayerNotifier extends StateNotifier<HlsPlayerState> {
  HlsPlayerNotifier() : super(const HlsPlayerState());

  void setInitialized(bool value) {
    state = state.copyWith(isInitialized: value);
  }

  void setPlaying(bool value) {
    state = state.copyWith(isPlaying: value);
  }

  void setBuffering(bool value) {
    state = state.copyWith(isBuffering: value);
  }

  void setLiveStream(bool value) {
    state = state.copyWith(isLiveStream: value);
  }

  void setPosition(Duration value) {
    state = state.copyWith(position: value);
  }

  void setDuration(Duration value) {
    state = state.copyWith(duration: value);
  }

  void setVolume(double value) {
    state = state.copyWith(volume: value);
  }

  void setError(String? value) {
    state = state.copyWith(error: value);
  }

  void reset() {
    state = const HlsPlayerState();
  }
}

final hlsPlayerProvider = StateNotifierProvider<HlsPlayerNotifier, HlsPlayerState>((ref) {
  return HlsPlayerNotifier();
});

// ============ 直播间列表 Provider (观众端) ============

/// 直播间列表状态
class LiveRoomListState {
  final List<Room> rooms;
  final bool isLoading;
  final String? error;

  const LiveRoomListState({
    this.rooms = const [],
    this.isLoading = false,
    this.error,
  });

  LiveRoomListState copyWith({
    List<Room>? rooms,
    bool? isLoading,
    String? error,
  }) {
    return LiveRoomListState(
      rooms: rooms ?? this.rooms,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 直播间列表管理
class LiveRoomListNotifier extends StateNotifier<LiveRoomListState> {
  final Ref ref;

  LiveRoomListNotifier(this.ref) : super(const LiveRoomListState(isLoading: true)) {
    loadRooms();
  }

  Future<void> loadRooms() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 模拟获取直播间列表
      // 实际应调用 roomService.getLiveRooms()
      final mockRooms = _generateMockRooms();
      state = state.copyWith(rooms: mockRooms, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> refreshRooms() async {
    await loadRooms();
  }

  List<Room> _generateMockRooms() {
    // 生成模拟直播间数据
    return [
      Room(
        id: 'room_001',
        name: '王者荣耀开黑',
        title: '王者5排,来上车!',
        ownerId: 'user_001',
        ownerName: '游戏主播小王',
        createdAt: DateTime.now(),
        isLive: true,
        status: 'live',
        hlsUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        audienceCount: 1234,
        tag: '王者荣耀',
      ),
      Room(
        id: 'room_002',
        name: '和平精英教学',
        title: '枪法教学,带你上分',
        ownerId: 'user_002',
        ownerName: '吃鸡达人',
        createdAt: DateTime.now(),
        isLive: true,
        status: 'live',
        hlsUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        audienceCount: 856,
        tag: '和平精英',
      ),
      Room(
        id: 'room_003',
        name: '英雄联盟对局',
        title: '峡谷之巅rank局',
        ownerId: 'user_003',
        ownerName: '电竞选手',
        createdAt: DateTime.now(),
        isLive: true,
        status: 'live',
        hlsUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        audienceCount: 2341,
        tag: '英雄联盟',
      ),
    ];
  }
}

final roomsProvider = StateNotifierProvider<LiveRoomListNotifier, LiveRoomListState>((ref) {
  return LiveRoomListNotifier(ref);
});

// ============ 游戏采集 Provider ============

/// 游戏采集状态
class GameCaptureState {
  final bool isInitialized;
  final bool isCapturing;
  final GameCaptureMode mode;
  final PipPosition pipPosition;
  final String? currentDisplayId;
  final String? error;

  const GameCaptureState({
    this.isInitialized = false,
    this.isCapturing = false,
    this.mode = GameCaptureMode.cameraOnly,
    this.pipPosition = PipPosition.topRight,
    this.currentDisplayId,
    this.error,
  });

  GameCaptureState copyWith({
    bool? isInitialized,
    bool? isCapturing,
    GameCaptureMode? mode,
    PipPosition? pipPosition,
    String? currentDisplayId,
    String? error,
  }) {
    return GameCaptureState(
      isInitialized: isInitialized ?? this.isInitialized,
      isCapturing: isCapturing ?? this.isCapturing,
      mode: mode ?? this.mode,
      pipPosition: pipPosition ?? this.pipPosition,
      currentDisplayId: currentDisplayId ?? this.currentDisplayId,
      error: error,
    );
  }
}

/// 游戏采集状态管理
class GameCaptureNotifier extends StateNotifier<GameCaptureState> {
  GameCaptureNotifier() : super(const GameCaptureState());

  void setInitialized(bool value) {
    state = state.copyWith(isInitialized: value);
  }

  void setCapturing(bool value) {
    state = state.copyWith(isCapturing: value);
  }

  void setMode(GameCaptureMode value) {
    state = state.copyWith(mode: value);
  }

  void setPipPosition(PipPosition value) {
    state = state.copyWith(pipPosition: value);
  }

  void setCurrentDisplayId(String? value) {
    state = state.copyWith(currentDisplayId: value);
  }

  void setError(String? value) {
    state = state.copyWith(error: value);
  }

  void reset() {
    state = const GameCaptureState();
  }
}

final gameCaptureProvider = StateNotifierProvider<GameCaptureNotifier, GameCaptureState>((ref) {
  return GameCaptureNotifier();
});
