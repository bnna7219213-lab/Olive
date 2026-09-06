import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/user_space_model.dart';
import '../../models/forum_model.dart';
import '../../providers/user_space_provider.dart';
import '../../providers/app_providers.dart';
import '../room/room_view.dart';

/// 用户个人空间页面
/// 展示用户资料、直播状态、帖子列表等内容
class UserSpaceView extends ConsumerStatefulWidget {
  final String userId;

  const UserSpaceView({super.key, required this.userId});

  @override
  ConsumerState<UserSpaceView> createState() => _UserSpaceViewState();
}

class _UserSpaceViewState extends ConsumerState<UserSpaceView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // 加载用户空间数据
    Future.microtask(() {
      ref.read(userSpaceProvider.notifier).loadUserSpace(widget.userId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userSpaceAsync = ref.watch(userSpaceProvider);

    return Scaffold(
      body: userSpaceAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _buildErrorView(error),
        data: (userSpace) => userSpace != null
            ? _buildContent(userSpace)
            : const Center(child: Text('用户不存在')),
      ),
    );
  }

  Widget _buildErrorView(Object error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('加载失败: $error', style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              ref.read(userSpaceProvider.notifier).loadUserSpace(widget.userId);
            },
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(UserSpace userSpace) {
    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) {
        return [
          _buildAppBar(userSpace),
          _buildUserInfo(userSpace),
          if (userSpace.isLive) _buildLiveCard(userSpace.currentLive!),
          _buildTabBar(),
        ];
      },
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPostsTab(),
          _buildLivesTab(),
        ],
      ),
    );
  }

  /// AppBar
  Widget _buildAppBar(UserSpace userSpace) {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).primaryColor,
                Theme.of(context).primaryColor.withAlpha((0.7 * 255).toInt()),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.share, color: Colors.white),
          onPressed: () => _shareUserSpace(userSpace),
        ),
        IconButton(
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onPressed: () => _showMoreOptions(userSpace),
        ),
      ],
    );
  }

  /// 用户信息区域
  Widget _buildUserInfo(UserSpace userSpace) {
    final currentUser = ref.watch(authProvider).user;
    final isSelf = currentUser?.id == userSpace.userId;

    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // 头像
            Transform.translate(
              offset: const Offset(0, -40),
              child: CircleAvatar(
                radius: 50,
                backgroundColor: Colors.white,
                child: CircleAvatar(
                  radius: 46,
                  backgroundImage: NetworkImage(userSpace.avatar),
                  onBackgroundImageError: (_, __) {},
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -30),
              child: Column(
                children: [
                  // 用户名
                  Text(
                    userSpace.userName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // 个性签名
                  if (userSpace.bio != null && userSpace.bio!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        userSpace.bio!,
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const SizedBox(height: 16),
                  // 数据统计
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatItem('帖子', userSpace.postCount),
                      _buildStatItem('粉丝', userSpace.followerCount),
                      _buildStatItem('关注', userSpace.followingCount),
                      _buildStatItem('直播', userSpace.liveCount),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 操作按钮
                  if (!isSelf) _buildActionButtons(userSpace),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 统计数据项
  Widget _buildStatItem(String label, int count) {
    return Column(
      children: [
        Text(
          _formatCount(count),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  /// 格式化数字
  String _formatCount(int count) {
    if (count >= 10000) {
      return '${(count / 10000).toStringAsFixed(1)}w';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return count.toString();
  }

  /// 操作按钮（关注、聊天等）
  Widget _buildActionButtons(UserSpace userSpace) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // 关注按钮
        _ActionButton(
          icon: userSpace.isFollowing ? Icons.check : Icons.add,
          label: userSpace.isFollowing ? '已关注' : '关注',
          isPrimary: !userSpace.isFollowing,
          onTap: () => _toggleFollow(userSpace),
        ),
        const SizedBox(width: 12),
        // 私信按钮
        _ActionButton(
          icon: Icons.chat_bubble_outline,
          label: '私信',
          isPrimary: false,
          onTap: () => _openChat(userSpace),
        ),
      ],
    );
  }

  /// 当前直播卡片
  Widget _buildLiveCard(LiveStatus live) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GestureDetector(
          onTap: () => _joinLive(live),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.red.withAlpha((0.3 * 255).toInt()),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  // 封面
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      image: live.coverUrl.isNotEmpty
                          ? DecorationImage(
                              image: NetworkImage(live.coverUrl),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: live.coverUrl.isEmpty
                        ? Center(
                            child: Icon(
                              live.liveType == LiveType.video
                                  ? Icons.videocam
                                  : Icons.headphones,
                              size: 64,
                              color: Colors.white54,
                            ),
                          )
                        : null,
                  ),
                  // 渐变遮罩
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withAlpha((0.7 * 255).toInt()),
                        ],
                      ),
                    ),
                  ),
                  // LIVE 标签
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 8, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 观看人数
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.visibility,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${live.viewerCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 底部信息
                  Positioned(
                    bottom: 12,
                    left: 12,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          live.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              live.liveType == LiveType.video
                                  ? Icons.videocam
                                  : Icons.headphones,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              live.durationText,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Text(
                                '进入直播间',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tab 栏
  Widget _buildTabBar() {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverTabBarDelegate(
        TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).primaryColor,
          unselectedLabelColor: Colors.grey,
          indicatorColor: Theme.of(context).primaryColor,
          tabs: const [
            Tab(text: '帖子'),
            Tab(text: '直播'),
          ],
        ),
      ),
    );
  }

  /// 帖子列表
  Widget _buildPostsTab() {
    final postsAsync = ref.watch(userPostsProvider(widget.userId));

    return postsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败: $e')),
      data: (posts) {
        if (posts.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.article_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('暂无帖子', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            return _PostCard(post: post);
          },
        );
      },
    );
  }

  /// 直播历史列表
  Widget _buildLivesTab() {
    final livesAsync = ref.watch(userLiveHistoryProvider(widget.userId));

    return livesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败: $e')),
      data: (lives) {
        if (lives.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.videocam_off_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('暂无直播记录', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: lives.length,
          itemBuilder: (context, index) {
            final live = lives[index];
            return _LiveHistoryCard(live: live);
          },
        );
      },
    );
  }

  // ========== 操作方法 ==========

  void _toggleFollow(UserSpace userSpace) async {
    final success = await ref.read(userSpaceProvider.notifier).toggleFollow();
    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userSpace.isFollowing ? '已取消关注' : '已关注'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openChat(UserSpace userSpace) {
    // TODO: 跳转到私信页面
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('私信功能开发中')),
    );
  }

  void _shareUserSpace(UserSpace userSpace) {
    // TODO: 分享个人空间
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('分享功能开发中')),
    );
  }

  void _showMoreOptions(UserSpace userSpace) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('拉黑'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.report),
              title: const Text('举报'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  void _joinLive(LiveStatus live) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RoomView(roomId: live.roomId),
      ),
    );
  }
}

/// 操作按钮
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: Theme.of(context).primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}

/// 帖子卡片
class _PostCard extends StatelessWidget {
  final ForumPost post;

  const _PostCard({required this.post});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 分类标签
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withAlpha((0.1 * 255).toInt()),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    post.category,
                    style: TextStyle(
                      color: Theme.of(context).primaryColor,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (post.isPinned) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber.withAlpha((0.1 * 255).toInt()),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.push_pin, size: 12, color: Colors.amber),
                        SizedBox(width: 2),
                        Text('置顶', style: TextStyle(color: Colors.amber, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  _formatTime(post.createdAt),
                  style: TextStyle(color: Colors.grey[500], fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 标题
            Text(
              post.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (post.content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                post.content,
                style: TextStyle(color: Colors.grey[700]),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 12),
            // 互动数据
            Row(
              children: [
                _InteractionItem(Icons.favorite_border, '${post.likeCount}'),
                const SizedBox(width: 16),
                _InteractionItem(Icons.chat_bubble_outline, '${post.commentCount}'),
                const SizedBox(width: 16),
                _InteractionItem(Icons.visibility, '${post.viewCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _InteractionItem(IconData icon, String count) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 4),
        Text(count, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    return '${time.month}/${time.day}';
  }
}

/// 直播历史卡片
class _LiveHistoryCard extends StatelessWidget {
  final LiveStatus live;

  const _LiveHistoryCard({required this.live});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // 封面
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 100,
                height: 60,
                color: Colors.grey[800],
                child: live.coverUrl.isNotEmpty
                    ? Image.network(live.coverUrl, fit: BoxFit.cover)
                    : Icon(
                        live.liveType == LiveType.video
                            ? Icons.videocam
                            : Icons.headphones,
                        color: Colors.white54,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            // 信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    live.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.visibility, size: 14, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        '${live.viewerCount}',
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                      const SizedBox(width: 4),
                      Text(
                        live.durationText,
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // 回放按钮
            IconButton(
              icon: const Icon(Icons.play_circle_outline),
              onPressed: () {
                // TODO: 跳转到回放
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('回放功能开发中')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// TabBar 代理
class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _SliverTabBarDelegate(this.tabBar);

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) {
    return false;
  }
}
