import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/live_type.dart';
import '../../models/room_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/circle_provider.dart';
import '../room/room_view.dart';
import '../room/video_live_view.dart';
import '../profile/profile_view.dart';
import '../auth/auth_dialog.dart';
import '../forum/forum_view.dart';
import '../circle/circle_list_view.dart';
import '../circle/create_circle_view.dart';

/// 首页 - 直播模式选择
class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A1A2E), Color(0xFF16213E), Color(0xFF0F3460)],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              // 顶部标题栏
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '游戏直播',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '选择你的直播模式',
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white70),
                              ),
                            ],
                          ),
                          if (authState.user != null)
                            GestureDetector(
                              onTap: () => _showUserMenu(context),
                              child: CircleAvatar(
                                radius: 24,
                                backgroundColor: Colors.white24,
                                child: Text(
                                  authState.user!.name[0].toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: () => AuthDialog.show(context),
                              icon: const Icon(Icons.login, size: 18),
                              label: const Text('登录/注册'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white24,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      Text(
                        '选择直播模式',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white70, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
              // 模式选择卡片
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _LiveModeCard(
                        modeInfo: LiveModeInfo.voiceMode,
                        onTap: () => _showLiveOptions(context, LiveMode.voice),
                      ),
                      const SizedBox(height: 16),
                      _LiveModeCard(
                        modeInfo: LiveModeInfo.videoMode,
                        onTap: () => _showLiveOptions(context, LiveMode.video),
                      ),
                      const SizedBox(height: 16),
                      // 圈子入口
                      _CircleModeCard(onTap: () => _openCircles(context)),
                      const SizedBox(height: 16),
                      // 论坛入口
                      _ForumModeCard(onTap: () => _openForum(context)),
                      // 圈内直播聚合展示
                      _buildCircleLiveSection(),
                    ],
                  ),
                ),
              ),
              // 底部功能入口
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        '快捷入口',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white70, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _QuickActionButton(icon: Icons.history, label: '观看历史', onTap: () {})),
                          const SizedBox(width: 12),
                          Expanded(child: _QuickActionButton(icon: Icons.favorite, label: '我的关注', onTap: () {})),
                          const SizedBox(width: 12),
                          Expanded(child: _QuickActionButton(icon: Icons.group_work, label: '我的空间', onTap: () => _openCircles(context))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _QuickActionButton(icon: Icons.settings, label: '设置', onTap: () => _showSettings(context))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLiveOptions(BuildContext context, LiveMode mode) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _LiveOptionsSheet(
        mode: mode,
        onCreateLive: () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(builder: (context) => CreateLiveView(mode: mode)));
        },
        onJoinLive: () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(builder: (context) => JoinLiveView(mode: mode)));
        },
        onWatchLive: () => Navigator.pop(context),
      ),
    );
  }

  void _showUserMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 24),
            ListTile(leading: const Icon(Icons.person, color: Colors.white), title: const Text('个人资料', style: TextStyle(color: Colors.white)), onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (context) => const ProfileView()));
            }),
            ListTile(leading: const Icon(Icons.logout, color: Colors.red), title: const Text('退出登录', style: TextStyle(color: Colors.red)), onTap: () {
              Navigator.pop(context);
              ref.read(authProvider.notifier).logout();
            }),
          ],
        ),
      ),
    );
  }

  void _showSettings(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => const SettingsView()));
  }

  void _openForum(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => const ForumView()));
  }

  void _openCircles(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => const CircleListView()));
  }

  /// 构建"圈内直播"聚合展示区
  Widget _buildCircleLiveSection() {
    final circleState = ref.watch(circleProvider);
    final circleRooms = circleState.allCircleRooms;

    if (circleRooms.isEmpty) return const SizedBox.shrink();

    final liveRooms = circleRooms.where((r) => r.isLive || r.status == 'live').toList();
    if (liveRooms.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Container(
              width: 4, height: 18,
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '圈内直播 · ${liveRooms.length}',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => _openCircles(context),
              child: Text('查看全部', style: TextStyle(color: Colors.deepPurple.shade200, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...liveRooms.map((room) => _CircleLiveRoomCard(room: room)),
      ],
    );
  }
}

/// 圈内直播房间卡片
class _CircleLiveRoomCard extends StatelessWidget {
  final Room room;
  const _CircleLiveRoomCard({required this.room});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withAlpha((0.08 * 255).toInt()),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: ListTile(
          leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: room.access == RoomAccess.circle
                  ? Colors.deepPurple.shade800
                  : Colors.grey.shade800,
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
              Text(room.name, style: const TextStyle(color: Colors.white, fontSize: 14)),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red.shade600,
                  borderRadius: BorderRadius.circular(4),
                ),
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
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => room.status == 'live' && room.hlsUrl != null
                    ? const SizedBox()  // 实际应导航到观众页或房间页
                    : RoomView(roomId: room.id),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 圈子入口卡片
class _CircleModeCard extends StatelessWidget {
  final VoidCallback onTap;

  const _CircleModeCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3B82F6).withAlpha((0.3 * 255).toInt()),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -20,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.1 * 255).toInt()),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const Text('🔵', style: TextStyle(fontSize: 40)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '我的空间',
                          style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '私密社交空间',
                          style: TextStyle(color: Colors.white.withAlpha((0.8 * 255).toInt()), fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios, color: Colors.white.withAlpha((0.6 * 255).toInt()), size: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 论坛入口卡片
class _ForumModeCard extends StatelessWidget {
  final VoidCallback onTap;

  const _ForumModeCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF667eea).withAlpha((0.3 * 255).toInt()),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -20,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.1 * 255).toInt()),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const Text('📝', style: TextStyle(fontSize: 40)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '论坛社区',
                          style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '分享交流，结识同好',
                          style: TextStyle(color: Colors.white.withAlpha((0.8 * 255).toInt()), fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios, color: Colors.white.withAlpha((0.6 * 255).toInt()), size: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 直播模式卡片
class _LiveModeCard extends StatelessWidget {
  final LiveModeInfo modeInfo;
  final VoidCallback onTap;

  const _LiveModeCard({required this.modeInfo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [modeInfo.color, modeInfo.color.withAlpha((0.7 * 255).toInt())], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: modeInfo.color.withAlpha((0.3 * 255).toInt()), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Stack(
          children: [
            Positioned(right: -20, top: -20, child: Container(width: 120, height: 120, decoration: BoxDecoration(color: Colors.white.withAlpha((0.1 * 255).toInt()), shape: BoxShape.circle))),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(modeInfo.icon, style: const TextStyle(fontSize: 40)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(modeInfo.title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                            Text(modeInfo.subtitle, style: TextStyle(color: Colors.white.withAlpha((0.8 * 255).toInt()), fontSize: 14)),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios, color: Colors.white.withAlpha((0.6 * 255).toInt()), size: 20),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ...modeInfo.features.take(3).map((feature) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                      const SizedBox(width: 12),
                      Text(feature, style: TextStyle(color: Colors.white.withAlpha((0.9 * 255).toInt()), fontSize: 13)),
                    ]),
                  )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: Colors.white.withAlpha((0.1 * 255).toInt()), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Icon(icon, color: Colors.white70, size: 28),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
    );
  }
}

/// 直播选项底部表单
class _LiveOptionsSheet extends StatelessWidget {
  final LiveMode mode;
  final VoidCallback onCreateLive;
  final VoidCallback onJoinLive;
  final VoidCallback onWatchLive;

  const _LiveOptionsSheet({required this.mode, required this.onCreateLive, required this.onJoinLive, required this.onWatchLive});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF1E1E2E), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 12),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(children: [
            Row(children: [
              Text(mode == LiveMode.voice ? '🎤' : '📹', style: const TextStyle(fontSize: 32)),
              const SizedBox(width: 16),
              Text(mode == LiveMode.voice ? '语音直播' : '游戏直播', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 32),
            _OptionTile(icon: Icons.add_circle_outline, title: '创建直播', subtitle: '开始新的直播', onTap: onCreateLive),
            const SizedBox(height: 12),
            _OptionTile(icon: Icons.login, title: '加入直播', subtitle: '输入房间号加入', onTap: onJoinLive),
            const SizedBox(height: 12),
            _OptionTile(icon: Icons.live_tv, title: '观看直播', subtitle: '浏览正在直播的房间', onTap: onWatchLive),
          ]),
        ),
        SizedBox(height: MediaQuery.of(context).padding.bottom + 24),
      ]),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _OptionTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withAlpha((0.08 * 255).toInt()), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withAlpha((0.1 * 255).toInt()), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: Colors.white70, size: 24)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
              Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ]),
      ),
    );
  }
}

// ============ 创建直播页面 ============

class CreateLiveView extends ConsumerStatefulWidget {
  final LiveMode mode;
  const CreateLiveView({super.key, required this.mode});
  @override
  ConsumerState<CreateLiveView> createState() => _CreateLiveViewState();
}

class _CreateLiveViewState extends ConsumerState<CreateLiveView> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _tagController = TextEditingController();
  final _passwordController = TextEditingController();
  RoomAccess _access = RoomAccess.public;
  int _maxUsers = 8;
  bool _allowApplyConnect = true;
  VideoResolution _resolution = VideoResolution.hd720;
  int _frameRate = 30;
  bool _useFrontCamera = true;
  bool _enableBeauty = false;

  @override
  void initState() {
    super.initState();
    // 预加载用户的圈列表（用于判断是否显示私密选项）
    Future.microtask(() {
      ref.read(circleProvider.notifier).loadMyCircles();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _tagController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 当前用户是否已加入圈（有圈才显示私密选项）
  bool get _hasCircles => ref.watch(circleProvider).hasMyCircles;

  /// 自动获取用户所在的唯一圈 ID（一人一圈）
  String? get _autoCircleId => ref.watch(circleProvider).onlyCircle?.id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.mode == LiveMode.voice ? '创建语音直播' : '创建游戏直播'), backgroundColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)])),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _buildCoverPreview(),
              const SizedBox(height: 24),
              _buildSectionTitle('基本信息'),
              const SizedBox(height: 16),
              TextFormField(controller: _titleController, style: const TextStyle(color: Colors.white), decoration: _inputDecoration('直播标题', Icons.title), validator: (v) => v?.isEmpty == true ? '请输入直播标题' : null),
              const SizedBox(height: 16),
              TextFormField(controller: _tagController, style: const TextStyle(color: Colors.white), decoration: _inputDecoration('直播标签（如：游戏、聊天）', Icons.tag)),
              const SizedBox(height: 24),
              _buildSectionTitle('访问权限'),
              const SizedBox(height: 16),
              _buildAccessSelector(),
              const SizedBox(height: 16),
              if (_access == RoomAccess.password)
                TextFormField(controller: _passwordController, style: const TextStyle(color: Colors.white), obscureText: true, decoration: _inputDecoration('房间密码', Icons.lock)),
              if (_access == RoomAccess.circle)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.lock, size: 14, color: Colors.deepPurple.shade200),
                      const SizedBox(width: 6),
                      Text('仅特定成员可访问',
                        style: TextStyle(color: Colors.deepPurple.shade200, fontSize: 12)),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              if (widget.mode == LiveMode.voice) ...[_buildSectionTitle('语音房间设置'), const SizedBox(height: 16), _buildVoiceSettings(), const SizedBox(height: 24)],
              if (widget.mode == LiveMode.video) ...[_buildSectionTitle('视频直播设置'), const SizedBox(height: 16), _buildVideoSettings(), const SizedBox(height: 24)],
              ElevatedButton(
                onPressed: _createLive,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.mode == LiveMode.voice ? const Color(0xFF6366F1) : const Color(0xFFEF4444),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('创建直播', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCoverPreview() {
    return Container(
      height: 180,
      decoration: BoxDecoration(color: Colors.white.withAlpha((0.1 * 255).toInt()), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.mode == LiveMode.voice ? Icons.mic : Icons.videocam, size: 48, color: Colors.white38),
            const SizedBox(height: 12),
            Text(widget.mode == LiveMode.voice ? '语音直播封面' : '视频直播预览', style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 8),
            TextButton.icon(onPressed: () {}, icon: const Icon(Icons.upload, size: 18), label: const Text('上传封面'), style: TextButton.styleFrom(foregroundColor: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) => Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600));

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38),
      prefixIcon: Icon(icon, color: Colors.white54),
      filled: true,
      fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: widget.mode == LiveMode.voice ? const Color(0xFF6366F1) : const Color(0xFFEF4444)),
      ),
    );
  }

  Widget _buildAccessSelector() {
    // 私密选项始终显示，无圈时点击引导创建
    final availableAccess = <RoomAccess>[
      RoomAccess.public,
      RoomAccess.password,
      RoomAccess.inviteOnly,
      RoomAccess.circle,
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: availableAccess.map((access) {
        final isSelected = _access == access;
        final isCircleOption = access == RoomAccess.circle;
        final hasCircle = _hasCircles;
        // 圈选项且无圈时禁用
        final disabled = isCircleOption && !hasCircle;

        return GestureDetector(
          onTap: disabled
              ? () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('请先通过「我的空间」加入或创建一个空间'),
                      action: SnackBarAction(
                        label: '去创建',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) => const CreateCircleView()),
                          );
                        },
                      ),
                      duration: const Duration(seconds: 5),
                    ),
                  );
                }
              : () => setState(() => _access = access),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? (widget.mode == LiveMode.voice
                      ? const Color(0xFF6366F1)
                      : const Color(0xFFEF4444))
                  : Colors.white.withAlpha((0.1 * 255).toInt()),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                access.icon,
                size: 16,
                color: disabled ? Colors.white38 : Colors.white70,
              ),
              const SizedBox(width: 6),
              Text(
                access.label,
                style: TextStyle(
                  color: disabled ? Colors.white38 : Colors.white,
                  fontSize: 13,
                ),
              ),
              if (isCircleOption && !hasCircle) ...[
                const SizedBox(width: 4),
                Icon(Icons.add_circle_outline, size: 12, color: Colors.white38),
              ],
            ]),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildVoiceSettings() {
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('最大连麦人数', style: TextStyle(color: Colors.white70)),
        Text('$_maxUsers 人', style: const TextStyle(color: Colors.white)),
      ]),
      Slider(value: _maxUsers.toDouble(), min: 2, max: 8, divisions: 6, activeColor: const Color(0xFF6366F1), onChanged: (v) => setState(() => _maxUsers = v.toInt())),
      SwitchListTile(title: const Text('允许观众申请连麦', style: TextStyle(color: Colors.white, fontSize: 14)), value: _allowApplyConnect, activeColor: const Color(0xFF6366F1), contentPadding: EdgeInsets.zero, onChanged: (v) => setState(() => _allowApplyConnect = v)),
    ]);
  }

  Widget _buildVideoSettings() {
    return Column(children: [
      const Align(alignment: Alignment.centerLeft, child: Text('视频分辨率', style: TextStyle(color: Colors.white70))),
      const SizedBox(height: 12),
      Row(
        children: VideoResolution.values.map((res) {
          final isSelected = _resolution == res;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _resolution = res),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEF4444) : Colors.white.withAlpha((0.1 * 255).toInt()),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(children: [
                  Text(res.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  Text('${res.width}x${res.height}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ]),
              ),
            ),
          );
        }).toList(),
      ),
      const SizedBox(height: 20),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('帧率', style: TextStyle(color: Colors.white70)), Text('$_frameRate fps', style: const TextStyle(color: Colors.white))]),
      Slider(value: _frameRate.toDouble(), min: 15, max: 60, divisions: 3, activeColor: const Color(0xFFEF4444), onChanged: (v) => setState(() => _frameRate = v.toInt())),
      SwitchListTile(title: const Text('使用前置摄像头', style: TextStyle(color: Colors.white, fontSize: 14)), value: _useFrontCamera, activeColor: const Color(0xFFEF4444), contentPadding: EdgeInsets.zero, onChanged: (v) => setState(() => _useFrontCamera = v)),
      SwitchListTile(title: const Text('开启美颜', style: TextStyle(color: Colors.white, fontSize: 14)), value: _enableBeauty, activeColor: const Color(0xFFEF4444), contentPadding: EdgeInsets.zero, onChanged: (v) => setState(() => _enableBeauty = v)),
    ]);
  }

  Future<void> _createLive() async {
    if (!_formKey.currentState!.validate()) return;
    final request = CreateRoomRequest(
      name: _titleController.text,
      tag: _tagController.text.isNotEmpty ? _tagController.text : null,
      access: _access,
      password: _access == RoomAccess.password ? _passwordController.text : null,
      // 私密模式：自动绑定到用户所在的第一个圈，用户无感知
      circleId: _access == RoomAccess.circle ? _autoCircleId : null,
      visibilityLevel: _access.visibilityLevel,
    );

    // 根据模式使用不同的创建方法
    final room = await ref.read(roomProvider.notifier).createRoom(
      request,
      mode: widget.mode,
    );

    if (mounted && room != null) {
      // 根据直播模式导航到不同页面
      if (widget.mode == LiveMode.video) {
        final config = VideoLiveConfig(
          resolution: _resolution,
          frameRate: _frameRate,
          useFrontCamera: _useFrontCamera,
          enableBeauty: _enableBeauty,
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => VideoLiveView(
              roomId: room.id,
              config: config,
            ),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => RoomView(roomId: room.id),
          ),
        );
      }
    }
  }
}

// ============ 加入直播页面 ============

class JoinLiveView extends ConsumerStatefulWidget {
  final LiveMode mode;
  const JoinLiveView({super.key, required this.mode});
  @override
  ConsumerState<JoinLiveView> createState() => _JoinLiveViewState();
}

class _JoinLiveViewState extends ConsumerState<JoinLiveView> {
  final _roomIdController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _roomIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.mode == LiveMode.voice ? '加入语音直播' : '加入游戏直播'), backgroundColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)])),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: _roomIdController,
              style: const TextStyle(color: Colors.white, fontSize: 18),
              keyboardType: TextInputType.text,
              textAlign: TextAlign.center,
              decoration: InputDecoration(hintText: '输入房间号', hintStyle: const TextStyle(color: Colors.white38), filled: true, fillColor: Colors.white.withAlpha((0.08 * 255).toInt()), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), prefixIcon: const Icon(Icons.meeting_room, color: Colors.white54)),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _joinLive,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.mode == LiveMode.voice ? const Color(0xFF6366F1) : const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white))) : const Text('加入直播', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _joinLive() async {
    if (_roomIdController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final success = await ref.read(roomProvider.notifier).joinRoom(
        _roomIdController.text,
        mode: widget.mode,
      );
      if (success && mounted) {
        if (widget.mode == LiveMode.video) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => VideoLiveView(roomId: _roomIdController.text),
            ),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => RoomView(roomId: _roomIdController.text),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

// ============ 设置页面 ============

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置'), backgroundColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)])),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _SettingsItem(icon: Icons.mic, title: '音频设置', onTap: () {}),
            _SettingsItem(icon: Icons.videocam, title: '视频设置', onTap: () {}),
            _SettingsItem(icon: Icons.notifications, title: '通知设置', onTap: () {}),
            _SettingsItem(icon: Icons.person, title: '账号设置', onTap: () {}),
            _SettingsItem(icon: Icons.info, title: '关于我们', onTap: () {}),
          ],
        ),
      ),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _SettingsItem({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
        child: Row(children: [
          Icon(icon, color: Colors.white70),
          const SizedBox(width: 16),
          Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16))),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ]),
      ),
    );
  }
}
