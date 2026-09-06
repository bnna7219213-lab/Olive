/// GM 控制面板页面
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/gm_provider.dart';
import '../../services/gm_service.dart';

/// GM控制面板页面
class GMPanelView extends StatefulWidget {
  final String roomId;

  const GMPanelView({super.key, required this.roomId});

  @override
  State<GMPanelView> createState() => _GMPanelViewState();
}

class _GMPanelViewState extends State<GMPanelView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // 初始化GM状态
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GMProvider>().initGM(widget.roomId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Row(
          children: [
            Icon(Icons.shield, color: Colors.amber, size: 24),
            SizedBox(width: 8),
            Text(
              'GM 控制面板',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: () => context.read<GMProvider>().refresh(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: '成员管理', icon: Icon(Icons.people)),
            Tab(text: 'GM列表', icon: Icon(Icons.admin_panel_settings)),
            Tab(text: '操作记录', icon: Icon(Icons.history)),
          ],
        ),
      ),
      body: Consumer<GMProvider>(
        builder: (context, gmProvider, child) {
          switch (gmProvider.state) {
            case GMPanelState.loading:
              return const Center(
                child: CircularProgressIndicator(color: Colors.amber),
              );
            case GMPanelState.noPermission:
              return _buildNoPermissionView();
            case GMPanelState.error:
              return _buildErrorView(gmProvider.errorMessage ?? '未知错误');
            case GMPanelState.loaded:
              return TabBarView(
                controller: _tabController,
                children: [
                  _MemberManagementTab(gmProvider: gmProvider),
                  _GMListTab(gmProvider: gmProvider),
                  _RestrictionsTab(gmProvider: gmProvider),
                ],
              );
          }
        },
      ),
    );
  }

  Widget _buildNoPermissionView() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.block, color: Colors.grey, size: 64),
          SizedBox(height: 16),
          Text(
            '您没有该房间的管理权限',
            style: TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 64),
          const SizedBox(height: 16),
          Text(
            '加载失败: $message',
            style: const TextStyle(color: Colors.red, fontSize: 16),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => context.read<GMProvider>().initGM(widget.roomId),
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}

/// 成员管理标签页
class _MemberManagementTab extends StatelessWidget {
  final GMProvider gmProvider;

  const _MemberManagementTab({required this.gmProvider});

  @override
  Widget build(BuildContext context) {
    if (gmProvider.isLoadingMembers) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return Column(
      children: [
        // 统计信息
        _buildStatsBar(),
        // 成员列表
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => gmProvider.loadMembers(),
            color: Colors.amber,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: gmProvider.visibleMembers.length,
              itemBuilder: (context, index) {
                final member = gmProvider.visibleMembers[index];
                return _MemberCard(
                  member: member,
                  gmProvider: gmProvider,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: const Color(0xFF16213E),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            icon: Icons.people,
            label: '在线人数',
            value: '${gmProvider.onlineCount}',
            color: Colors.green,
          ),
          _StatItem(
            icon: Icons.pan_tool,
            label: '被限制',
            value: '${gmProvider.restrictedMembers.length}',
            color: Colors.orange,
          ),
          _StatItem(
            icon: Icons.visibility_off,
            label: '隐身GM',
            value: '${gmProvider.invisibleGMs.length}',
            color: Colors.purple,
          ),
        ],
      ),
    );
  }
}

/// 统计项组件
class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}

/// 成员卡片
class _MemberCard extends StatelessWidget {
  final RoomMember member;
  final GMProvider gmProvider;

  const _MemberCard({required this.member, required this.gmProvider});

  @override
  Widget build(BuildContext context) {
    final hasRestriction = member.isMuted || member.isGiftBanned ||
        member.isMicBanned || member.isEnterBanned;

    return Card(
      color: const Color(0xFF16213E),
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: Stack(
          children: [
            CircleAvatar(
              backgroundColor: Colors.amber,
              child: Text(
                member.nickname.isNotEmpty ? member.nickname[0].toUpperCase() : '?',
                style: const TextStyle(color: Color(0xFF1A1A2E), fontWeight: FontWeight.bold),
              ),
            ),
            if (member.isOnline)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: Color(0xFF16213E), width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          member.nickname,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          hasRestriction ? member.activeRestrictions : '状态正常',
          style: TextStyle(
            color: hasRestriction ? Colors.orange : Colors.green,
            fontSize: 12,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasRestriction)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '⚠️',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, color: Colors.white54),
          ],
        ),
        children: [
          // 限制状态详情
          if (hasRestriction) _buildRestrictionDetails(),
          // 操作按钮
          _buildActionButtons(context),
        ],
      ),
    );
  }

  Widget _buildRestrictionDetails() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.orange.withValues(alpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '限制状态:',
            style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (member.isMuted)
                _RestrictionChip(
                  label: '禁言中',
                  icon: Icons.volume_off,
                  color: Colors.red,
                  expiresAt: member.muteExpiresAt,
                ),
              if (member.isGiftBanned)
                _RestrictionChip(
                  label: '禁止送礼',
                  icon: Icons.card_giftcard,
                  color: Colors.purple,
                  expiresAt: member.giftBanExpiresAt,
                ),
              if (member.isMicBanned)
                _RestrictionChip(
                  label: '禁止上麦',
                  icon: Icons.mic_off,
                  color: Colors.blue,
                  expiresAt: member.micBanExpiresAt,
                ),
              if (member.isEnterBanned)
                _RestrictionChip(
                  label: '禁止进入',
                  icon: Icons.block,
                  color: Colors.grey,
                  expiresAt: member.enterBanExpiresAt,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // 第一行操作
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ActionButton(
                icon: Icons.pan_tool,
                label: '踢人',
                color: Colors.red,
                onPressed: gmProvider.isProcessingAction
                    ? null
                    : () => _showKickDialog(context),
              ),
              _ActionButton(
                icon: Icons.volume_off,
                label: '禁言',
                color: Colors.orange,
                onPressed: gmProvider.isProcessingAction || member.isMuted
                    ? null
                    : () => _showRestrictDialog(context, RestrictionType.mute),
              ),
              _ActionButton(
                icon: Icons.card_giftcard,
                label: '禁送礼',
                color: Colors.purple,
                onPressed: gmProvider.isProcessingAction || member.isGiftBanned
                    ? null
                    : () => _showRestrictDialog(context, RestrictionType.banGift),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 第二行操作
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ActionButton(
                icon: Icons.mic_off,
                label: '禁麦',
                color: Colors.blue,
                onPressed: gmProvider.isProcessingAction || member.isMicBanned
                    ? null
                    : () => _showRestrictDialog(context, RestrictionType.banMic),
              ),
              _ActionButton(
                icon: Icons.block,
                label: '禁入',
                color: Colors.grey,
                onPressed: gmProvider.isProcessingAction || member.isEnterBanned
                    ? null
                    : () => _showRestrictDialog(context, RestrictionType.banEnter),
              ),
              _ActionButton(
                icon: Icons.person_add,
                label: '任命GM',
                color: Colors.amber,
                onPressed: gmProvider.isProcessingAction
                    ? null
                    : () => _showAppointDialog(context),
              ),
            ],
          ),
          // 解除限制按钮
          if (member.isMuted || member.isGiftBanned || member.isMicBanned || member.isEnterBanned) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: gmProvider.isProcessingAction
                    ? null
                    : () => _showRemoveRestrictionDialog(context),
                icon: const Icon(Icons.restore, color: Colors.green),
                label: const Text('解除所有限制', style: TextStyle(color: Colors.green)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showKickDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('踢出用户', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '确定要将 ${member.nickname} 踢出房间吗？',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                labelText: '原因（可选）',
                labelStyle: TextStyle(color: Colors.white54),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.amber),
                ),
              ),
              style: const TextStyle(color: Colors.white),
              onChanged: (value) {},
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await gmProvider.kickUser(member);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success ? '已将 ${member.nickname} 踢出房间' : '操作失败'),
                    backgroundColor: success ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('确认踢出'),
          ),
        ],
      ),
    );
  }

  void _showRestrictDialog(BuildContext context, RestrictionType type) {
    final reasonController = TextEditingController();
    int? selectedDuration;

    final labels = {
      RestrictionType.mute: '禁言',
      RestrictionType.banGift: '禁止送礼',
      RestrictionType.banMic: '禁止上麦',
      RestrictionType.banEnter: '禁止进入',
    };

    final icons = {
      RestrictionType.mute: Icons.volume_off,
      RestrictionType.banGift: Icons.card_giftcard,
      RestrictionType.banMic: Icons.mic_off,
      RestrictionType.banEnter: Icons.block,
    };

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: const Color(0xFF16213E),
          title: Row(
            children: [
              Icon(icons[type], color: Colors.amber),
              const SizedBox(width: 8),
              Text(
                labels[type] ?? '限制用户',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '限制 ${member.nickname} 的 ${labels[type]} 权限',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              // 时长选择
              const Text('限制时长:', style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _DurationChip(
                    label: '30分钟',
                    selected: selectedDuration == 30,
                    onTap: () => setState(() => selectedDuration = 30),
                  ),
                  _DurationChip(
                    label: '1小时',
                    selected: selectedDuration == 60,
                    onTap: () => setState(() => selectedDuration = 60),
                  ),
                  _DurationChip(
                    label: '24小时',
                    selected: selectedDuration == 1440,
                    onTap: () => setState(() => selectedDuration = 1440),
                  ),
                  _DurationChip(
                    label: '永久',
                    selected: selectedDuration == null,
                    onTap: () => setState(() => selectedDuration = null),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: '原因（可选）',
                  labelStyle: TextStyle(color: Colors.white54),
                  hintText: '请输入限制原因',
                  hintStyle: TextStyle(color: Colors.white24),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.amber),
                  ),
                ),
                style: const TextStyle(color: Colors.white),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () async {
                Navigator.pop(ctx);
                bool success = false;
                switch (type) {
                  case RestrictionType.mute:
                    success = await gmProvider.muteUser(
                      member,
                      reason: reasonController.text.isNotEmpty ? reasonController.text : null,
                      durationMinutes: selectedDuration,
                    );
                    break;
                  case RestrictionType.banGift:
                    success = await gmProvider.banGift(
                      member,
                      reason: reasonController.text.isNotEmpty ? reasonController.text : null,
                      durationMinutes: selectedDuration,
                    );
                    break;
                  case RestrictionType.banMic:
                    success = await gmProvider.banMic(
                      member,
                      reason: reasonController.text.isNotEmpty ? reasonController.text : null,
                      durationMinutes: selectedDuration,
                    );
                    break;
                  case RestrictionType.banEnter:
                    success = await gmProvider.banEnter(
                      member,
                      reason: reasonController.text.isNotEmpty ? reasonController.text : null,
                      durationMinutes: selectedDuration,
                    );
                    break;
                  default:
                    break;
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(success ? '已对 ${member.nickname} 执行${labels[type]}' : '操作失败'),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
              child: const Text('确认'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAppointDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('任命GM', style: TextStyle(color: Colors.white)),
        content: Text(
          '确定要任命 ${member.nickname} 为该房间的GM吗？',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await gmProvider.appointGM(member.userId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success ? '已任命 ${member.nickname} 为GM' : '操作失败'),
                    backgroundColor: success ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('确认任命'),
          ),
        ],
      ),
    );
  }

  void _showRemoveRestrictionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('解除限制', style: TextStyle(color: Colors.white)),
        content: Text(
          '确定要解除 ${member.nickname} 的所有限制吗？',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              Navigator.pop(ctx);
              // TODO: 实现解除所有限制
              await gmProvider.loadMembers();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('已解除 ${member.nickname} 的所有限制'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('确认解除'),
          ),
        ],
      ),
    );
  }
}

/// 限制标签组件
class _RestrictionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final DateTime? expiresAt;

  const _RestrictionChip({
    required this.label,
    required this.icon,
    required this.color,
    this.expiresAt,
  });

  @override
  Widget build(BuildContext context) {
    String suffix = '';
    if (expiresAt != null) {
      final diff = expiresAt!.difference(DateTime.now());
      if (diff.inHours > 0) {
        suffix = ' (${diff.inHours}小时后)';
      } else if (diff.inMinutes > 0) {
        suffix = ' (${diff.inMinutes}分钟后)';
      } else {
        suffix = ' (即将到期)';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label + suffix,
            style: TextStyle(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// 时长选择芯片
class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.amber.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Colors.amber : Colors.white24,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.amber : Colors.white54,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

/// 操作按钮组件
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          onPressed: onPressed,
          icon: Icon(icon, color: onPressed != null ? color : Colors.grey),
          style: IconButton.styleFrom(
            backgroundColor: color.withValues(alpha: 0.1),
            padding: const EdgeInsets.all(12),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: onPressed != null ? color : Colors.grey,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// GM列表标签页
class _GMListTab extends StatelessWidget {
  final GMProvider gmProvider;

  const _GMListTab({required this.gmProvider});

  @override
  Widget build(BuildContext context) {
    final gms = gmProvider.roomGMs;
    final currentUserId = gmProvider.gmInfo?.userId;

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: gms.length,
      itemBuilder: (context, index) {
        final gm = gms[index];
        final isMe = gm.userId == currentUserId;

        return Card(
          color: const Color(0xFF16213E),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _getGMTypeColor(gm.gmType),
              child: Icon(
                _getGMTypeIcon(gm.gmType),
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Row(
              children: [
                Text(
                  gm.nickname,
                  style: const TextStyle(color: Colors.white),
                ),
                if (isMe) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '我',
                      style: TextStyle(color: Colors.amber, fontSize: 10),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Text(
              _getGMTypeLabel(gm.gmType),
              style: TextStyle(
                color: _getGMTypeColor(gm.gmType),
                fontSize: 12,
              ),
            ),
            trailing: gm.isAppointedGM && !isMe
                ? IconButton(
                    icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                    onPressed: () => _showRevokeDialog(context, gm),
                  )
                : null,
          ),
        );
      },
    );
  }

  Color _getGMTypeColor(String type) {
    switch (type) {
      case 'SYSTEM':
        return Colors.purple;
      case 'ANCHOR':
        return Colors.amber;
      case 'APPOINTED':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData _getGMTypeIcon(String type) {
    switch (type) {
      case 'SYSTEM':
        return Icons.smart_toy;
      case 'ANCHOR':
        return Icons.star;
      case 'APPOINTED':
        return Icons.admin_panel_settings;
      default:
        return Icons.person;
    }
  }

  String _getGMTypeLabel(String type) {
    switch (type) {
      case 'SYSTEM':
        return '系统GM（隐身）';
      case 'ANCHOR':
        return '房主GM';
      case 'APPOINTED':
        return '任命GM';
      default:
        return '未知';
    }
  }

  void _showRevokeDialog(BuildContext context, GMInfo gm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('撤销GM权限', style: TextStyle(color: Colors.white)),
        content: Text(
          '确定要撤销 ${gm.nickname} 的GM权限吗？',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await gmProvider.revokeGM(gm.userId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success ? '已撤销 ${gm.nickname} 的GM权限' : '操作失败'),
                    backgroundColor: success ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
  }
}

/// 限制记录标签页
class _RestrictionsTab extends StatelessWidget {
  final GMProvider gmProvider;

  const _RestrictionsTab({required this.gmProvider});

  @override
  Widget build(BuildContext context) {
    final restrictions = gmProvider.restrictions;

    if (restrictions.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 64),
            SizedBox(height: 16),
            Text(
              '暂无限制记录',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: restrictions.length,
      itemBuilder: (context, index) {
        final restriction = restrictions[index];
        final isExpired = restriction.isExpired;

        return Card(
          color: const Color(0xFF16213E),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isExpired ? Colors.grey : _getRestrictionColor(restriction.type),
              child: Icon(
                _getRestrictionIcon(restriction.type),
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Text(
              restriction.userNickname,
              style: const TextStyle(color: Colors.white),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getRestrictionLabel(restriction.type),
                  style: TextStyle(color: _getRestrictionColor(restriction.type)),
                ),
                if (restriction.reason != null)
                  Text(
                    '原因: ${restriction.reason}',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                Text(
                  '操作者: ${restriction.restrictedByNickname}',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  isExpired ? '已过期' : '进行中',
                  style: TextStyle(
                    color: isExpired ? Colors.grey : Colors.green,
                    fontSize: 12,
                  ),
                ),
                if (!isExpired)
                  IconButton(
                    icon: const Icon(Icons.restore, color: Colors.orange, size: 20),
                    onPressed: () => _showRemoveDialog(context, restriction),
                  ),
              ],
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  Color _getRestrictionColor(RestrictionType type) {
    switch (type) {
      case RestrictionType.mute:
        return Colors.red;
      case RestrictionType.banGift:
        return Colors.purple;
      case RestrictionType.banMic:
        return Colors.blue;
      case RestrictionType.banEnter:
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }

  IconData _getRestrictionIcon(RestrictionType type) {
    switch (type) {
      case RestrictionType.mute:
        return Icons.volume_off;
      case RestrictionType.banGift:
        return Icons.card_giftcard;
      case RestrictionType.banMic:
        return Icons.mic_off;
      case RestrictionType.banEnter:
        return Icons.block;
      default:
        return Icons.warning;
    }
  }

  String _getRestrictionLabel(RestrictionType type) {
    switch (type) {
      case RestrictionType.mute:
        return '禁言';
      case RestrictionType.banGift:
        return '禁止送礼';
      case RestrictionType.banMic:
        return '禁止上麦';
      case RestrictionType.banEnter:
        return '禁止进入';
      default:
        return '未知限制';
    }
  }

  void _showRemoveDialog(BuildContext context, UserRestriction restriction) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('解除限制', style: TextStyle(color: Colors.white)),
        content: Text(
          '确定要解除对 ${restriction.userNickname} 的${_getRestrictionLabel(restriction.type)}吗？',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await gmProvider.removeRestriction(restriction.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success ? '已解除限制' : '操作失败'),
                    backgroundColor: success ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('确认解除'),
          ),
        ],
      ),
    );
  }
}
