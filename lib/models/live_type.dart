import 'package:flutter/material.dart';
import 'room_model.dart';

/// 直播模式枚举
enum LiveMode {
  /// 语音直播模式 - 低带宽、高互动、纯音频连麦
  voice,

  /// 游戏直播模式 - 视频推流、摄像头采集、高画质
  video,
}

/// 直播类型数据模型
class LiveType {
  /// 直播ID
  final String id;

  /// 直播模式
  final LiveMode mode;

  /// 直播标题
  final String title;

  /// 直播标签
  final String? tag;

  /// 封面图片
  final String? coverUrl;

  /// 创建时间
  final DateTime createdAt;

  /// 直播状态
  final LiveStatus status;

  const LiveType({
    required this.id,
    required this.mode,
    required this.title,
    this.tag,
    this.coverUrl,
    required this.createdAt,
    this.status = LiveStatus.idle,
  });

  factory LiveType.fromJson(Map<String, dynamic> json) => LiveType(
    id: json['id'] as String,
    mode: LiveMode.values.firstWhere((e) => e.name == json['mode'], orElse: () => LiveMode.voice),
    title: json['title'] as String,
    tag: json['tag'] as String?,
    coverUrl: json['coverUrl'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String),
    status: LiveStatus.values.firstWhere((e) => e.name == json['status'], orElse: () => LiveStatus.idle),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode.name,
    'title': title,
    'tag': tag,
    'coverUrl': coverUrl,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
  };
}

/// 直播状态
enum LiveStatus {
  /// 空闲/未开始
  idle,

  /// 准备中
  preparing,

  /// 直播中
  live,

  /// 已结束
  ended,
}

/// 语音直播配置
class VoiceLiveConfig {
  /// 最大连麦人数 (2-8)
  final int maxConnectUsers;

  /// 是否需要密码
  final bool requirePassword;

  /// 房间密码
  final String? password;

  /// 访问权限
  final RoomAccess access;

  /// 是否允许听众申请连麦
  final bool allowApplyConnect;

  /// 是否开启语音聊天室模式
  final bool chatRoomMode;

  const VoiceLiveConfig({
    this.maxConnectUsers = 8,
    this.requirePassword = false,
    this.password,
    this.access = RoomAccess.public,
    this.allowApplyConnect = true,
    this.chatRoomMode = false,
  });

  VoiceLiveConfig copyWith({
    int? maxConnectUsers,
    bool? requirePassword,
    String? password,
    RoomAccess? access,
    bool? allowApplyConnect,
    bool? chatRoomMode,
  }) {
    return VoiceLiveConfig(
      maxConnectUsers: maxConnectUsers ?? this.maxConnectUsers,
      requirePassword: requirePassword ?? this.requirePassword,
      password: password ?? this.password,
      access: access ?? this.access,
      allowApplyConnect: allowApplyConnect ?? this.allowApplyConnect,
      chatRoomMode: chatRoomMode ?? this.chatRoomMode,
    );
  }

  factory VoiceLiveConfig.fromJson(Map<String, dynamic> json) => VoiceLiveConfig(
    maxConnectUsers: json['maxConnectUsers'] as int? ?? 8,
    requirePassword: json['requirePassword'] as bool? ?? false,
    password: json['password'] as String?,
    access: RoomAccess.values.firstWhere((e) => e.name == json['access'], orElse: () => RoomAccess.public),
    allowApplyConnect: json['allowApplyConnect'] as bool? ?? true,
    chatRoomMode: json['chatRoomMode'] as bool? ?? false,
  );
}

/// 视频直播配置
class VideoLiveConfig {
  /// 视频分辨率
  final VideoResolution resolution;

  /// 视频帧率
  final int frameRate;

  /// 视频码率 (kbps)
  final int videoBitrate;

  /// 音频码率 (kbps)
  final int audioBitrate;

  /// 是否使用前置摄像头
  final bool useFrontCamera;

  /// 是否开启美颜
  final bool enableBeauty;

  /// 美颜强度 (0-100)
  final int beautyLevel;

  /// 是否开启镜像
  final bool mirrorVideo;

  /// 推流协议
  final StreamProtocol streamProtocol;

  /// 推流地址
  final String? streamUrl;

  /// 是否允许连麦
  final bool allowConnect;

  /// 最大连麦人数
  final int maxConnectUsers;

  const VideoLiveConfig({
    this.resolution = VideoResolution.hd720,
    this.frameRate = 30,
    this.videoBitrate = 2500,
    this.audioBitrate = 128,
    this.useFrontCamera = true,
    this.enableBeauty = false,
    this.beautyLevel = 50,
    this.mirrorVideo = true,
    this.streamProtocol = StreamProtocol.rtmp,
    this.streamUrl,
    this.allowConnect = true,
    this.maxConnectUsers = 4,
  });

  VideoLiveConfig copyWith({
    VideoResolution? resolution,
    int? frameRate,
    int? videoBitrate,
    int? audioBitrate,
    bool? useFrontCamera,
    bool? enableBeauty,
    int? beautyLevel,
    bool? mirrorVideo,
    StreamProtocol? streamProtocol,
    String? streamUrl,
    bool? allowConnect,
    int? maxConnectUsers,
  }) {
    return VideoLiveConfig(
      resolution: resolution ?? this.resolution,
      frameRate: frameRate ?? this.frameRate,
      videoBitrate: videoBitrate ?? this.videoBitrate,
      audioBitrate: audioBitrate ?? this.audioBitrate,
      useFrontCamera: useFrontCamera ?? this.useFrontCamera,
      enableBeauty: enableBeauty ?? this.enableBeauty,
      beautyLevel: beautyLevel ?? this.beautyLevel,
      mirrorVideo: mirrorVideo ?? this.mirrorVideo,
      streamProtocol: streamProtocol ?? this.streamProtocol,
      streamUrl: streamUrl ?? this.streamUrl,
      allowConnect: allowConnect ?? this.allowConnect,
      maxConnectUsers: maxConnectUsers ?? this.maxConnectUsers,
    );
  }

  factory VideoLiveConfig.fromJson(Map<String, dynamic> json) => VideoLiveConfig(
    resolution: VideoResolution.values.firstWhere(
      (e) => e.name == json['resolution'],
      orElse: () => VideoResolution.hd720,
    ),
    frameRate: json['frameRate'] as int? ?? 30,
    videoBitrate: json['videoBitrate'] as int? ?? 2500,
    audioBitrate: json['audioBitrate'] as int? ?? 128,
    useFrontCamera: json['useFrontCamera'] as bool? ?? true,
    enableBeauty: json['enableBeauty'] as bool? ?? false,
    beautyLevel: json['beautyLevel'] as int? ?? 50,
    mirrorVideo: json['mirrorVideo'] as bool? ?? true,
    streamProtocol: StreamProtocol.values.firstWhere(
      (e) => e.name == json['streamProtocol'],
      orElse: () => StreamProtocol.rtmp,
    ),
    streamUrl: json['streamUrl'] as String?,
    allowConnect: json['allowConnect'] as bool? ?? true,
    maxConnectUsers: json['maxConnectUsers'] as int? ?? 4,
  );
}

/// 视频分辨率
enum VideoResolution {
  sd480(640, 480, '480P', 1500),
  hd720(1280, 720, '720P', 2500),
  hd1080(1920, 1080, '1080P', 4500);

  const VideoResolution(this.width, this.height, this.label, this.recommendedBitrate);

  final int width;
  final int height;
  final String label;
  final int recommendedBitrate; // 推荐码率 kbps

  Size get size => Size(width.toDouble(), height.toDouble());
}

/// 推流协议
enum StreamProtocol {
  rtmp('RTMP', 'rtmp://', '低延迟，稳定可靠'),
  srt('SRT', 'srt://', '抗丢包，适合不稳定网络'),
  whip('WHIP', 'https://', 'WebRTC原生协议');

  const StreamProtocol(this.name, this.prefix, this.description);

  final String name;
  final String prefix;
  final String description;
}

/// 直播模式扩展方法
extension LiveModeExtension on LiveMode {
  String get displayName {
    switch (this) {
      case LiveMode.voice:
        return '语音直播';
      case LiveMode.video:
        return '游戏直播';
    }
  }

  String get description {
    switch (this) {
      case LiveMode.voice:
        return '低带宽 · 高互动 · 纯语音连麦';
      case LiveMode.video:
        return '高画质 · 强表现 · 视频推流';
    }
  }

  String get icon {
    switch (this) {
      case LiveMode.voice:
        return '🎤';
      case LiveMode.video:
        return '📹';
    }
  }

  Color get primaryColor {
    switch (this) {
      case LiveMode.voice:
        return const Color(0xFF6366F1); // 靛蓝色
      case LiveMode.video:
        return const Color(0xFFEF4444); // 红色
    }
  }

  Color get secondaryColor {
    switch (this) {
      case LiveMode.voice:
        return const Color(0xFF818CF8);
      case LiveMode.video:
        return const Color(0xFFF87171);
    }
  }
}

/// 直播模式选择信息
class LiveModeInfo {
  final LiveMode mode;
  final String title;
  final String subtitle;
  final String icon;
  final Color color;
  final List<String> features;

  const LiveModeInfo({
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.features,
  });

  static const voiceMode = LiveModeInfo(
    mode: LiveMode.voice,
    title: '语音直播',
    subtitle: '低带宽 · 高互动 · 纯语音连麦',
    icon: '🎤',
    color: Color(0xFF6366F1),
    features: [
      '纯音频流，极低带宽占用',
      '支持多人语音连麦',
      '适合游戏陪玩、语音聊天室',
      '保护隐私，无需露脸',
    ],
  );

  static const videoMode = LiveModeInfo(
    mode: LiveMode.video,
    title: '游戏直播',
    subtitle: '高画质 · 强表现 · 视频推流',
    icon: '📹',
    color: Color(0xFFEF4444),
    features: [
      '1080P 高清视频画质',
      '支持屏幕/摄像头直播',
      '游戏画面实时推流',
      '适合游戏教学、娱乐直播',
    ],
  );
}
