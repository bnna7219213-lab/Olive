/// 圈详情页 - 展示圈信息、成员列表、管理操作
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/circle_model.dart';
import '../../providers/circle_provider.dart';
import '../room/room_view.dart';
import 'edit_circle_view.dart';

class CircleDetailView extends ConsumerStatefulWidget {
  final String circleId;

  const CircleDetailView({super.key, required this.circleId});

  @override
  ConsumerState<CircleDetailView> createState() => _CircleDetailViewState();
}

class _CircleDetailViewState extends ConsumerState<CircleDetailView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    Future.microtask(() async {
      await ref.read(circleProvider.notifier).loadCircleDetail(widget.circleId);
      await ref.read(circleProvider.notifier).loadMembers(widget.circleId);
      await ref.read(circleProvider.notifier).loadCircleRooms(widget.circleId);
      // 如果是管理员，加载待审批申请
      final circle = ref.read(circleProvider).currentCircle;
      if (circle != null && circle.isAdmin) {
        await ref
            .read(circleProvider.notifier)
            .loadPendingApplications(widget.circleId);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(circleProvider);
    final circle = state.currentCircle;

    if (state.isLoading) {
      return Scaffold(
        appBar: AppBar(
            backgroundColor: Colors.transparent, elevation: 0),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
            ),
          ),
          child: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (circle == null) {
      return Scaffold(
        appBar: AppBar(
            backgroundColor: Colors.transparent, elevation: 0),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
            ),
          ),
          child: const Center(
              child: Text('圈不存在或已删除',
                  style: TextStyle(color: Colors.white54))),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(circle.name,
            style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (circle.isJoined && circle.isAdmin)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              color: const Color(0xFF1E1E2E),
              onSelected: (value) => _handleMenuAction(value, circle),
              itemBuilder: (context) => [
                if (circle.isOwner)
                  const PopupMenuItem(
                      value: 'edit', child: Text('编辑圈信息')),
                const PopupMenuItem(
                    value: 'invite', child: Text('邀请成员')),
                const PopupMenuItem(
                    value: 'leave', child: Text('退出圈')),
              ],
            ),
          if (circle.isJoined && !circle.isAdmin)
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white54),
              onPressed: () => _confirmLeave(circle),
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
          ),
        ),
        child: Column(
          children: [
            // 圈信息头部
            _buildCircleHeader(circle),
            const SizedBox(height: 8),

            // 操作按钮（未加入时显示）
            if (!circle.isJoined) _buildJoinSection(circle, state),

            // Tab
            TabBar(
              controller: _tabController,
              indicatorColor: const Color(0xFF6366F1),
              indicatorWeight: 3,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              tabs: [
                Tab(text: '成员 (${circle.memberCount})'),
                Tab(text: '直播中 (${state.circleRooms.where((r) => r.isLive || r.status == 'live').length})'),
                if (circle.isAdmin)
                  Tab(text: '申请 (${state.pendingApplications.length})')
                else
                  const Tab(text: '关于'),
              ],
            ),

            // Tab 内容
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildMembersTab(state),
                  _buildLiveRoomsTab(state),
                  if (circle.isAdmin)
                    _buildApplicationsTab(state)
                  else
                    _buildAboutTab(circle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 圈信息头部
  Widget _buildCircleHeader(Circle circle) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头像
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha((0.15 * 255).toInt()),
              borderRadius: BorderRadius.circular(18),
            ),
            child: circle.avatar != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.network(circle.avatar!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                              circle.type.icon,
                              color: Colors.white,
                              size: 32,
                            )),
                  )
                : Icon(circle.type.icon, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          // 信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(circle.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        )),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: circle.type.icon == Icons.lock
                            ? Colors.red.withAlpha((0.15 * 255).toInt())
                            : Colors.blue.withAlpha((0.15 * 255).toInt()),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        circle.type.label,
                        style: TextStyle(
                          color: circle.type.icon == Icons.lock
                              ? Colors.redAccent
                              : Colors.blueAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (circle.description != null)
                  Text(circle.description!,
                      style: TextStyle(
                        color: Colors.white.withAlpha((0.6 * 255).toInt()),
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.people_outline,
                        size: 14, color: Colors.white38),
                    const SizedBox(width: 4),
                    Text('圈主: ${circle.ownerName}',
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12)),
                    const SizedBox(width: 16),
                    const Icon(Icons.person_outline,
                        size: 14, color: Colors.white38),
                    const SizedBox(width: 4),
                    Text('${circle.memberCount} 成员',
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12)),
                    if (circle.userTier != null) ...[
                      const SizedBox(width: 12),
                      _buildTierBadge(circle.userTier!),
                    ],
                  ],
                ),
                // 标签
                if (circle.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: circle.tags
                        .take(5)
                        .map((tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white
                                    .withAlpha((0.08 * 255).toInt()),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('#$tag',
                                  style: const TextStyle(
                                      color: Colors.white54, fontSize: 11)),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 加入区域（未加入时显示）
  Widget _buildJoinSection(Circle circle, CircleNotifier state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: circle.mode == InviteMode.open
              ? () => _joinCircle(circle)
              : circle.mode == InviteMode.apply
                  ? () => _showApplySheet(circle)
                  : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
            disabledBackgroundColor:
                Colors.white.withAlpha((0.1 * 255).toInt()),
            disabledForegroundColor: Colors.white38,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(
            circle.mode == InviteMode.open
                ? '加入圈子'
                : circle.mode == InviteMode.apply
                    ? '申请加入'
                    : '仅受邀可加入',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  /// 成员列表 Tab
  Widget _buildMembersTab(CircleNotifier state) {
    if (state.isLoadingMembers) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.members.isEmpty) {
      return const Center(
        child: Text('暂无成员', style: TextStyle(color: Colors.white38)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: state.members.length,
      separatorBuilder: (_, __) =>
          Divider(color: Colors.white.withAlpha((0.05 * 255).toInt())),
      itemBuilder: (context, index) {
        final member = state.members[index];
        return ListTile(
          leading: CircleAvatar(
            radius: 20,
            backgroundColor: Colors.white24,
            backgroundImage: member.avatar != null
                ? NetworkImage(member.avatar!)
                : null,
            child: member.avatar == null
                ? Text(member.displayName[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white))
                : null,
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(member.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white)),
              ),
              const SizedBox(width: 8),
              // 圈层等级徽章
              _buildTierBadge(member.tier),
            ],
          ),
          subtitle: Text(member.memberRoleEnum.label,
              style: TextStyle(
                  color: member.memberRoleEnum.color, fontSize: 12)),
          trailing: member.memberRoleEnum == MemberRole.member
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: member.memberRoleEnum.color
                        .withAlpha((0.15 * 255).toInt()),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(member.memberRoleEnum.label,
                      style: TextStyle(
                        color: member.memberRoleEnum.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      )),
                ),
        );
      },
    );
  }

  /// 圈层等级徽章
  Widget _buildTierBadge(int tier) {
    // 层级越高颜色越深
    final colors = [Colors.grey, Colors.blue, Colors.purple, Colors.orange, Colors.red, Colors.amber];
    final color = colors[(tier ~/ 17).clamp(0, colors.length - 1)];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(80), width: 0.5),
      ),
      child: Text('Lv.$tier',
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          )),
    );
  }

  /// 圈内直播 Tab
  Widget _buildLiveRoomsTab(CircleNotifier state) {
    final rooms = state.circleRooms;
    final liveRooms = rooms.where((r) => r.isLive || r.status == 'live').toList();

    if (state.isLoadingCircleRooms) {
      return const Center(child: CircularProgressIndicator());
    }

    if (liveRooms.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.live_tv, size: 48, color: Colors.white.withAlpha(40)),
            const SizedBox(height: 12),
            Text('暂无活跃直播', style: TextStyle(color: Colors.white38, fontSize: 14)),
            const SizedBox(height: 4),
            Text('圈内成员开播后会出现在这里', style: TextStyle(color: Colors.white24, fontSize: 12)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: liveRooms.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final room = liveRooms[index];
        return Container(
          decoration: BoxDecoration(
            color: Colors.white.withAlpha((0.08 * 255).toInt()),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: ListTile(
            leading: Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade800,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  room.name.isNotEmpty ? room.name[0].toUpperCase() : 'L',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            title: Row(
              children: [
                Expanded(child: Text(room.name, style: const TextStyle(color: Colors.white, fontSize: 14), overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(4)),
                  child: const Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            subtitle: Text(
              '${room.ownerName} · ${room.audienceCount ?? 0} 观众',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            trailing: Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 14),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(
                builder: (context) => RoomView(roomId: room.id),
              ));
            },
          ),
        );
      },
    );
  }

  /// 申请列表 Tab（管理员）
  Widget _buildApplicationsTab(CircleNotifier state) {
    if (state.pendingApplications.isEmpty) {
      return const Center(
        child: Text('暂无待审批申请',
            style: TextStyle(color: Colors.white38)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: state.pendingApplications.length,
      separatorBuilder: (_, __) =>
          Divider(color: Colors.white.withAlpha((0.05 * 255).toInt())),
      itemBuilder: (context, index) {
        final app = state.pendingApplications[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha((0.05 * 255).toInt()),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white24,
                    backgroundImage: app.avatar != null
                        ? NetworkImage(app.avatar!)
                        : null,
                    child: app.avatar == null
                        ? Text(
                            (app.nickname ?? app.username)[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(app.nickname ?? app.username,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500)),
                        Text(app.createdAt.toString().substring(0, 16),
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              if (app.message != null && app.message!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha((0.05 * 255).toInt()),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('"${app.message}"',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _approveApplication(app, false),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                    ),
                    child: const Text('拒绝'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _approveApplication(app, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('通过'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// 关于 Tab
  Widget _buildAboutTab(Circle circle) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildInfoTile(Icons.category, '圈类型', circle.type.label),
        _buildInfoTile(Icons.vpn_key, '邀请模式', circle.mode.label),
        _buildInfoTile(Icons.people, '成员上限',
            '${circle.memberCount}/${circle.maxMembers}'),
        _buildInfoTile(
            Icons.person, '圈主', circle.ownerName),
        _buildInfoTile(Icons.calendar_today, '创建时间',
            circle.createdAt.toString().substring(0, 10)),
        if (circle.tags.isNotEmpty)
          _buildInfoTile(Icons.tag, '标签', circle.tags.join(', ')),
      ],
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: Colors.white38, size: 20),
          const SizedBox(width: 12),
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 14)),
          const Spacer(),
          Text(value,
              style:
                  const TextStyle(color: Colors.white, fontSize: 14)),
        ],
      ),
    );
  }

  // ============================================================
  // 操作方法
  // ============================================================

  void _joinCircle(Circle circle) {
    _showConfirmDialog(
      '加入圈子',
      '确定要加入「${circle.name}」吗？',
      () async {
        await ref.read(circleProvider.notifier).applyToJoin(circle.id);
        if (mounted) {
          await ref
              .read(circleProvider.notifier)
              .loadCircleDetail(circle.id);
        }
      },
    );
  }

  void _showApplySheet(Circle circle) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24,
            MediaQuery.of(context).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 24),
            const Text('申请加入',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('向「${circle.name}」圈主发送申请',
                style: const TextStyle(color: Colors.white54, fontSize: 14)),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              maxLines: 3,
              decoration: InputDecoration(
                hintText: '说点什么吧...（选填）',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await ref
                      .read(circleProvider.notifier)
                      .applyToJoin(circle.id,
                          message: controller.text.trim());
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('申请已发送，请等待审批'),
                        backgroundColor: Color(0xFF6366F1),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('发送申请',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveApplication(
      CircleApplication app, bool approved) async {
    await ref
        .read(circleProvider.notifier)
        .approveApplication(app.circleId, app.id, approved);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approved ? '已通过申请' : '已拒绝申请'),
          backgroundColor: approved ? Colors.green : Colors.red,
        ),
      );
    }
  }

  void _confirmLeave(Circle circle) {
    _showConfirmDialog(
      '退出圈子',
      circle.isOwner
          ? '你是圈主，退出前请先转让圈主权限'
          : '确定要退出「${circle.name}」吗？',
      circle.isOwner
          ? null
          : () async {
              final success = await ref
                  .read(circleProvider.notifier)
                  .leaveCircle(circle.id);
              if (mounted && success) Navigator.pop(context);
            },
    );
  }

  void _handleMenuAction(String action, Circle circle) {
    switch (action) {
      case 'edit':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EditCircleView(circleId: circle.id),
          ),
        ).then((_) async {
          // 返回后刷新详情
          await ref.read(circleProvider.notifier).loadCircleDetail(circle.id);
        });
        break;
      case 'invite':
        _showInviteDialog(circle);
        break;
      case 'leave':
        _confirmLeave(circle);
        break;
    }
  }

  void _showInviteDialog(Circle circle) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('邀请成员',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: '输入用户 ID',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              if (controller.text.trim().isNotEmpty) {
                await ref
                    .read(circleProvider.notifier)
                    .inviteMember(circle.id, controller.text.trim(), null);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('邀请已发送'),
                      backgroundColor: Color(0xFF6366F1),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1)),
            child: const Text('邀请',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showConfirmDialog(
      String title, String message, VoidCallback? onConfirm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(message,
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('取消', style: TextStyle(color: Colors.white54)),
          ),
          if (onConfirm != null)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                onConfirm();
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent),
              child: const Text('确定',
                  style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
    );
  }
}
