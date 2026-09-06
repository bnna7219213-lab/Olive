/// 消息类型枚举
enum MessageType {
  /// 系统消息
  system,
  /// 用户文字消息
  text,
  /// 表情弹幕
  emoji,
  /// 礼物消息
  gift,
}

/// 聊天气泡方向
enum BubbleDirection {
  left,
  right,
}

/// 聊天消息模型
class ChatMessage {
  final String id;
  final MessageType type;
  final String senderId;
  final String senderName;
  final String? content;
  final String? emoji;
  final GiftInfo? gift;
  final DateTime timestamp;
  final bool isMe;

  const ChatMessage({
    required this.id,
    required this.type,
    required this.senderId,
    required this.senderName,
    this.content,
    this.emoji,
    this.gift,
    required this.timestamp,
    this.isMe = false,
  });

  BubbleDirection get direction => isMe ? BubbleDirection.right : BubbleDirection.left;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'senderId': senderId,
    'senderName': senderName,
    'content': content,
    'emoji': emoji,
    'gift': gift?.toJson(),
    'timestamp': timestamp.toIso8601String(),
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json, String currentUserId) {
    final senderId = json['senderId'] as String;
    return ChatMessage(
      id: json['id'] as String,
      type: MessageType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => MessageType.text,
      ),
      senderId: senderId,
      senderName: json['senderName'] as String,
      content: json['content'] as String?,
      emoji: json['emoji'] as String?,
      gift: json['gift'] != null
          ? GiftInfo.fromJson(json['gift'] as Map<String, dynamic>)
          : null,
      timestamp: DateTime.parse(json['timestamp'] as String),
      isMe: senderId == currentUserId,
    );
  }

  /// 创建系统消息
  factory ChatMessage.system(String content) {
    return ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: MessageType.system,
      senderId: 'system',
      senderName: '系统',
      content: content,
      timestamp: DateTime.now(),
    );
  }
}

/// 礼物信息
class GiftInfo {
  final String id;
  final String name;
  final int price;
  final String? imageUrl;
  final String? animationUrl;
  final bool hasAnimation;

  const GiftInfo({
    required this.id,
    required this.name,
    required this.price,
    this.imageUrl,
    this.animationUrl,
    this.hasAnimation = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'imageUrl': imageUrl,
    'animationUrl': animationUrl,
    'hasAnimation': hasAnimation,
  };

  factory GiftInfo.fromJson(Map<String, dynamic> json) {
    return GiftInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      price: json['price'] as int,
      imageUrl: json['imageUrl'] as String?,
      animationUrl: json['animationUrl'] as String?,
      hasAnimation: json['hasAnimation'] as bool? ?? false,
    );
  }
}

/// 预设表情列表
class EmojiPreset {
  static const List<String> common = [
    '👏', '😂', '😍', '🎉', '🔥', '💯', '👍', '❤️',
    '🎮', '🎧', '😎', '🤔', '😅', '🙌', '✨', '🌟',
  ];
}
