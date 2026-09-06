import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/room_model.dart';
import '../../models/chat_model.dart';
import '../../providers/app_providers.dart';
import '../../services/permission_service.dart';
import '../gm/gm_panel_view.dart';

/// 语音房间视图
class RoomView extends ConsumerStatefulWidget {
  final String? roomId;

  const RoomView({super.key, this.roomId});

  @override
  ConsumerState<RoomView> createState() => _RoomViewState();
}

class _RoomViewState extends ConsumerState<RoomView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _chatController = TextEditingController();
  final _chatFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // 如果传入roomId，直接加入
    if (widget.roomId != null) {
      Future.microtask(() {
        ref.read(roomProvider.notifier).joinRoom(widget.roomId!);
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatController.dispose();
    _chatFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final roomState = ref.watch(roomProvider);
    final room = roomState.currentRoom;

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('房间')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(room.name, style: const TextStyle(fontSize: 16)),
            Text(
              roomState.isPublishing ? '🔴 直播中' : '在线',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          // 房间归属标识（当房间属于私密组时显示，无文字说明）
          if (room.circleId != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(Icons.group_work, size: 20, color: Colors.deepPurple.shade200),
            ),
          if (roomState.isOwner)
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () => _showRoomSettings(),
            ),
          IconButton(
            icon: const Icon(Icons.people),
            onPressed: () => _showParticipants(),
          ),
          // GM控制面板入口
          IconButton(
            icon: const Icon(Icons.shield, color: Colors.amber),
            onPressed: () => _openGMPanel(),
            tooltip: 'GM控制面板',
          ),
        ],
      ),
      body: Column(
        children: [
          // 连麦席位区
          Expanded(
            flex: 2,
            child: _buildSeatArea(roomState),
          ),

          // Tab切换区
          Container(
            color: Theme.of(context).cardColor,
            child: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: '💬 聊天'),
                Tab(text: '👥 人员'),
              ],
            ),
          ),

          // Tab内容区
          Expanded(
            flex: 3,
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildChatArea(),
                _buildParticipantsArea(room),
              ],
            ),
          ),

          // 底部控制栏
          _BottomControls(roomState: roomState),
        ],
      ),
    );
  }

  /// 构建麦位区域
  Widget _buildSeatArea(RoomState roomState) {
    final room = roomState.currentRoom!;
    final seatCount = room.maxSpeakers;

    // 生成麦位列表
    final seats = List.generate(seatCount, (index) {
      if (index < room.seats.length) {
        return room.seats[index];
      }
      return SeatState(index: index);
    });

    return Container(
      padding: const EdgeInsets.all(12),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.75,
        ),
        itemCount: seatCount,
        itemBuilder: (context, index) {
          final seat = index < seats.length ? seats[index] : SeatState(index: index);
          return _VoiceSeatWidget(
            seat: seat,
            isOwner: roomState.isOwner,
            mySeatIndex: roomState.mySeatIndex,
            onTap: () => _handleSeatTap(index, seat, roomState),
          );
        },
      ),
    );
  }

  /// 处理麦位点击
  void _handleSeatTap(int index, SeatState seat, RoomState roomState) {
    final isMySeat = roomState.mySeatIndex == index;

    if (seat.isEmpty) {
      // 空位 - 申请上麦
      if (!roomState.isOnSeat && roomState.isAudience) {
        _showSpeakRequestDialog(index);
      } else if (!roomState.isOnSeat) {
        // 直接上麦（非听众需要申请）
        ref.read(roomProvider.notifier).requestSpeak(index);
      }
    } else if (isMySeat) {
      // 自己的麦位 - 下麦
      _showLeaveSeatDialog();
    } else if (roomState.isOwner) {
      // 房主操作其他人的麦位
      _showSeatManagementDialog(seat);
    }
  }

  /// 申请上麦对话框
  void _showSpeakRequestDialog(int seatIndex) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('申请上麦'),
        content: Text('是否申请上第 ${seatIndex + 1} 号麦位？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(roomProvider.notifier).requestSpeak(seatIndex);
            },
            child: const Text('申请'),
          ),
        ],
      ),
    );
  }

  /// 下麦对话框
  void _showLeaveSeatDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('下麦'),
        content: const Text('确定要下麦吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(roomProvider.notifier).leaveSeat();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 麦位管理对话框（房主操作）
  void _showSeatManagementDialog(SeatState seat) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic_off),
              title: const Text('禁言'),
              onTap: () {
                Navigator.pop(context);
                if (seat.userId != null) {
                  ref.read(roomProvider.notifier).muteUser(seat.userId!);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.eject),
              title: const Text('请下麦'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 发送请下麦信令
              },
            ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline, color: Colors.red),
              title: const Text('踢出房间', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                if (seat.userId != null) {
                  ref.read(roomProvider.notifier).kickUser(seat.userId!);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 构建聊天区域
  Widget _buildChatArea() {
    final messages = ref.watch(chatProvider);

    return Column(
      children: [
        // 消息列表
        Expanded(
          child: messages.isEmpty
              ? const Center(
                  child: Text(
                    '暂无消息，开始聊天吧~',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    return _ChatBubble(message: messages[index]);
                  },
                ),
        ),

        // 输入区域
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border(
              top: BorderSide(color: Colors.grey.shade800),
            ),
          ),
          child: Row(
            children: [
              // 表情按钮
              IconButton(
                icon: const Icon(Icons.emoji_emotions_outlined),
                onPressed: () => _showEmojiPicker(),
              ),

              // 输入框
              Expanded(
                child: TextField(
                  controller: _chatController,
                  focusNode: _chatFocusNode,
                  decoration: const InputDecoration(
                    hintText: '说点什么...',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),

              const SizedBox(width: 8),

              // 发送按钮
              IconButton(
                icon: const Icon(Icons.send),
                onPressed: _sendMessage,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 发送消息
  void _sendMessage() {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;

    ref.read(chatProvider.notifier).sendMessage(text);
    _chatController.clear();
    _chatFocusNode.requestFocus();
  }

  /// 表情选择器
  void _showEmojiPicker() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: EmojiPreset.common.map((emoji) {
            return InkWell(
              onTap: () {
                Navigator.pop(context);
                ref.read(chatProvider.notifier).sendEmoji(emoji);
              },
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade800),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// 打开GM控制面板
  void _openGMPanel() {
    final roomState = ref.read(roomProvider);
    if (roomState.currentRoom == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GMPanelView(roomId: roomState.currentRoom!.id),
      ),
    );
  }

  /// 构建参与者区域
  Widget _buildParticipantsArea(Room room) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // 房主
        _ParticipantTile(
          participant: room.owner,
          isOwner: true,
          onAction: null,
        ),

        // 连麦嘉宾
        if (room.speakers.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('连麦嘉宾', style: TextStyle(color: Colors.grey)),
          ),
          ...room.speakers.map((p) => _ParticipantTile(
            participant: p,
            isOwner: false,
            onAction: room.ownerId == ref.read(roomProvider).currentUserId
                ? () => _showParticipantActions(p)
                : null,
          )),
        ],

        // 普通听众
        if (room.audience.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('听众', style: TextStyle(color: Colors.grey)),
          ),
          ...room.audience.map((p) => _ParticipantTile(
            participant: p,
            isOwner: false,
            onAction: null,
          )),
        ],
      ],
    );
  }

  void _showParticipantActions(RoomParticipant participant) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic),
              title: const Text('邀请上麦'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 发送邀请上麦信令
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_off),
              title: const Text('禁言'),
              onTap: () {
                Navigator.pop(context);
                ref.read(roomProvider.notifier).muteUser(participant.userId);
              },
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.red),
              title: const Text('踢出房间', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                ref.read(roomProvider.notifier).kickUser(participant.userId);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 显示房间设置（房主）
  void _showRoomSettings() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑房间信息'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 打开编辑页面
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('分享房间'),
              onTap: () {
                Navigator.pop(context);
                // TODO: 分享功能
              },
            ),
            ListTile(
              leading: const Icon(Icons.stop_circle, color: Colors.red),
              title: const Text('关闭房间', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _confirmCloseRoom();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmCloseRoom() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('关闭房间'),
        content: const Text('确定要关闭房间吗？所有成员将被移出。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(context);
              ref.read(roomProvider.notifier).leaveRoom();
              Navigator.pop(context);
            },
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 显示参与者列表
  void _showParticipants() {
    final room = ref.read(roomProvider).currentRoom;
    if (room == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text(
                    '参与人员 (${room.participants.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: room.participants.length,
                itemBuilder: (context, index) {
                  final p = room.participants[index];
                  return ListTile(
                    leading: CircleAvatar(
                      child: Text(p.userName.substring(0, 1)),
                    ),
                    title: Text(p.userName),
                    subtitle: Text(
                      p.role == RoomRole.owner
                          ? '房主'
                          : p.role == RoomRole.speaker
                              ? '嘉宾'
                              : '听众',
                    ),
                    trailing: p.isOnSeat
                        ? Chip(
                            label: Text('${p.seatIndex! + 1}号麦'),
                            padding: EdgeInsets.zero,
                          )
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 麦位组件
class _VoiceSeatWidget extends StatelessWidget {
  final SeatState seat;
  final bool isOwner;
  final int? mySeatIndex;
  final VoidCallback onTap;

  const _VoiceSeatWidget({
    required this.seat,
    required this.isOwner,
    required this.mySeatIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMySeat = mySeatIndex == seat.index;
    final isOccupied = seat.isOccupied;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isMySeat
              ? Colors.deepPurple.withOpacity(0.3)
              : isOccupied
                  ? Colors.grey.shade800
                  : Colors.grey.shade900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isMySeat
                ? Colors.deepPurple
                : isOccupied
                    ? Colors.grey.shade600
                    : Colors.grey.shade700,
            width: isMySeat ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 头像/Mic图标
            CircleAvatar(
              radius: 24,
              backgroundColor: isOccupied
                  ? (seat.isSpeaking ? Colors.green : Colors.grey)
                  : Colors.grey.shade700,
              child: Icon(
                isOccupied
                    ? (seat.isMuted ? Icons.mic_off : Icons.mic)
                    : Icons.add,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),

            // 用户名
            Text(
              seat.userName ?? '空位',
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            // 状态标签
            if (isMySeat)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.deepPurple,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('我', style: TextStyle(fontSize: 10)),
              ),

            // 麦位编号
            if (!isMySeat)
              Text(
                '${seat.index + 1}号',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
              ),
          ],
        ),
      ),
    );
  }
}

/// 聊天气泡
class _ChatBubble extends StatelessWidget {
  final ChatMessage message;

  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.type == MessageType.system) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          message.content ?? '',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
          textAlign: TextAlign.center,
        ),
      );
    }

    if (message.type == MessageType.emoji) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: message.isMe
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            Text(
              message.emoji ?? '',
              style: const TextStyle(fontSize: 32),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: message.isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isMe) ...[
            CircleAvatar(
              radius: 14,
              child: Text(message.senderName.substring(0, 1)),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: message.isMe
                    ? Colors.deepPurple
                    : Colors.grey.shade800,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!message.isMe)
                    Text(
                      message.senderName,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  Text(message.content ?? ''),
                ],
              ),
            ),
          ),
          if (message.isMe) const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// 参与者列表项
class _ParticipantTile extends StatelessWidget {
  final RoomParticipant participant;
  final bool isOwner;
  final VoidCallback? onAction;

  const _ParticipantTile({
    required this.participant,
    required this.isOwner,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: participant.role == RoomRole.owner
            ? Colors.deepPurple
            : participant.role == RoomRole.speaker
                ? Colors.teal
                : Colors.grey,
        child: Text(participant.userName.substring(0, 1)),
      ),
      title: Row(
        children: [
          Text(participant.userName),
          if (participant.role == RoomRole.owner)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Chip(
                label: Text('房主', style: TextStyle(fontSize: 10)),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
        ],
      ),
      subtitle: Text(
        participant.role == RoomRole.owner
            ? '房主'
            : participant.role == RoomRole.speaker
                ? '嘉宾 · ${participant.seatIndex != null ? '${participant.seatIndex! + 1}号麦' : '已上麦'}'
                : '听众',
      ),
      trailing: onAction != null
          ? IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: onAction,
            )
          : participant.isOnSeat
              ? Icon(
                  participant.isMuted ? Icons.mic_off : Icons.mic,
                  color: participant.isMuted ? Colors.red : Colors.green,
                )
              : null,
    );
  }
}

/// 底部控制栏
class _BottomControls extends ConsumerStatefulWidget {
  final RoomState roomState;

  const _BottomControls({required this.roomState});

  @override
  ConsumerState<_BottomControls> createState() => _BottomControlsState();
}

class _BottomControlsState extends ConsumerState<_BottomControls> {
  bool _isCheckingPermissions = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // 静音按钮
            _ControlButton(
              icon: widget.roomState.isMuted ? Icons.mic_off : Icons.mic,
              label: widget.roomState.isMuted ? '静音' : '麦开',
              isActive: !widget.roomState.isMuted,
              onTap: widget.roomState.isOnSeat
                  ? () => ref.read(roomProvider.notifier).toggleMute()
                  : null,
            ),

            // 上麦/下麦按钮
            if (!widget.roomState.isOnSeat)
              _ControlButton(
                icon: Icons.add_circle_outline,
                label: '上麦',
                isActive: true,
                onTap: () => _handleJoinSeat(context),
              )
            else
              _ControlButton(
                icon: Icons.remove_circle_outline,
                label: '下麦',
                isActive: false,
                onTap: () => ref.read(roomProvider.notifier).leaveSeat(),
              ),

            // 礼物按钮
            _ControlButton(
              icon: Icons.card_giftcard,
              label: '礼物',
              isActive: false,
              onTap: () {
                // TODO: 打开礼物面板
              },
            ),

            // 推流按钮
            _ControlButton(
              icon: widget.roomState.isPublishing ? Icons.stop : Icons.play_arrow,
              label: widget.roomState.isPublishing ? '停止' : '开播',
              isActive: widget.roomState.isPublishing,
              color: widget.roomState.isPublishing ? Colors.red : Colors.green,
              onTap: widget.roomState.isOwner
                  ? () {
                      if (widget.roomState.isPublishing) {
                        // TODO: 停止推流
                      } else {
                        _showStartPublishDialog(context);
                      }
                    }
                  : null,
            ),

            // 离开按钮
            _ControlButton(
              icon: Icons.exit_to_app,
              label: '离开',
              isActive: false,
              color: Colors.red,
              onTap: () {
                ref.read(roomProvider.notifier).leaveRoom();
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 处理上麦请求
  Future<void> _handleJoinSeat(BuildContext context) async {
    // 检查权限
    if (_isCheckingPermissions) return;

    setState(() => _isCheckingPermissions = true);

    try {
      final permissionService = PermissionService();
      final states = await permissionService.requestLivePermissions();

      // 检查是否有权限被永久拒绝
      final hasPermanentlyDenied = states.values.any((s) => s.isPermanentlyDenied);
      final allGranted = states.values.every((s) => s.isGranted);

      if (mounted) {
        if (allGranted) {
          // 权限已获取，打开麦位选择
          _showSeatSelectionDialog();
        } else if (hasPermanentlyDenied) {
          // 有权限被永久拒绝，显示设置提示
          _showSettingsDialog();
        } else {
          // 部分权限被拒绝，但可以继续
          _showSeatSelectionDialog();
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingPermissions = false);
      }
    }
  }

  /// 显示麦位选择对话框
  void _showSeatSelectionDialog() {
    final room = ref.read(roomProvider).currentRoom;
    if (room == null) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '选择上麦方式',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.mic)),
              title: const Text('语音连麦'),
              subtitle: const Text('仅发送语音，适用于语音聊天室'),
              onTap: () {
                Navigator.pop(context);
                ref.read(roomProvider.notifier).requestSpeak(0);
              },
            ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.videocam)),
              title: const Text('视频连麦'),
              subtitle: const Text('发送语音和视频，适用于视频直播'),
              onTap: () {
                Navigator.pop(context);
                ref.read(roomProvider.notifier).requestSpeak(0);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  /// 显示设置提示对话框
  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.orange),
            SizedBox(width: 8),
            Text('权限未完成'),
          ],
        ),
        content: const Text(
          '部分权限被永久拒绝，请在系统设置中手动开启:\n\n'
          '• 麦克风权限 - 用于语音通话\n'
          '• 摄像头权限 - 用于视频通话\n'
          '• 屏幕录制权限 - 用于游戏直播',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              PermissionService().openSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  /// 显示开始推流对话框
  void _showStartPublishDialog(BuildContext context) {
    final room = ref.read(roomProvider).currentRoom;
    if (room == null) return;

    final whipUrl = 'wss://your-srs-server/rtc/v1/whip/?app=live&stream=${room.id}';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('开始推流'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('WHIP 推流地址：'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                whipUrl,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '确认开始推流到 SRS 服务器？',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(roomProvider.notifier).startPublishing(whipUrl);
            },
            child: const Text('开始推流'),
          ),
        ],
      ),
    );
  }
}

/// 控制按钮组件
class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final Color? color;
  final VoidCallback? onTap;

  const _ControlButton({
    required this.icon,
    required this.label,
    this.isActive = true,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? (isActive ? Colors.green : Colors.grey);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: effectiveColor, size: 28),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: effectiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
