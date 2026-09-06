/// 论坛页面
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/forum_provider.dart';
import '../../models/forum_model.dart';
import '../../models/region_model.dart';
import '../../core/api_config.dart';
import '../../widgets/region_picker.dart';
import 'post_detail_view.dart';
import 'create_post_view.dart';

/// 论坛主页面
class ForumView extends ConsumerStatefulWidget {
  const ForumView({super.key});

  @override
  ConsumerState<ForumView> createState() => _ForumViewState();
}

class _ForumViewState extends ConsumerState<ForumView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  RegionPath? _filterRegion; // 地区筛选（可选，默认全部）

  final List<Map<String, dynamic>> _categories = [
    {'key': 'ALL', 'label': '全部'},
    {'key': 'LIFE', 'label': '生活'},
    {'key': 'TECH', 'label': '技术'},
    {'key': 'GAME', 'label': '游戏'},
    {'key': 'TALK', 'label': '闲聊'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    // 初始加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(forumProvider.notifier).loadPosts(refresh: true);
      ref.read(forumProvider.notifier).loadEssencePosts();
    });

    // 滚动监听，加载更多
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      ref.read(forumProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('论坛', style: TextStyle(color: Colors.white)),
        actions: [
          // 地区筛选按钮
          IconButton(
            icon: Icon(
              _filterRegion != null ? Icons.location_on : Icons.location_on_outlined,
              color: _filterRegion != null ? Colors.amber : Colors.white70,
            ),
            tooltip: _filterRegion?.shortName ?? '选择地区',
            onPressed: _showRegionFilter,
          ),
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            onPressed: _showSearch,
          ),
          IconButton(
            icon: const Icon(Icons.add, color: Colors.amber),
            onPressed: _createPost,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: '推荐'),
            Tab(text: '精华'),
            Tab(text: '我的'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPostList(),
          _buildEssenceList(),
          _buildMyPosts(),
        ],
      ),
    );
  }

  /// 推荐帖子列表
  Widget _buildPostList() {
    final forumState = ref.watch(forumProvider);
    if (forumState.isLoading && forumState.posts.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return Column(
      children: [
        // 分类选择
        _buildCategorySelector(forumState),
        // 帖子列表
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => forumState.loadPosts(category: forumState.currentCategory, refresh: true),
            color: Colors.amber,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: forumState.posts.length + (forumState.isLoadingMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= forumState.posts.length) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(color: Colors.amber),
                    ),
                  );
                }
                return _PostCard(post: forumState.posts[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  /// 分类选择器
  Widget _buildCategorySelector(ForumProvider forumState) {
    return Container(
      height: 50,
      color: const Color(0xFF16213E),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = forumState.currentCategory == category['key'] ||
              (forumState.currentCategory == null && category['key'] == 'ALL');

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                final cat = category['key'] == 'ALL' ? null : category['key'];
                ref.read(forumProvider.notifier).loadPosts(category: cat, refresh: true);
              },
              child: Chip(
                label: Text(
                  category['label'],
                  style: TextStyle(
                    color: isSelected ? const Color(0xFF1A1A2E) : Colors.white70,
                  ),
                ),
                backgroundColor: isSelected ? Colors.amber : Colors.transparent,
                side: BorderSide(
                  color: isSelected ? Colors.amber : Colors.white24,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 精华帖列表
  Widget _buildEssenceList() {
    final forumState = ref.watch(forumProvider);
    if (forumState.essencePosts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.star_border, color: Colors.amber, size: 64),
            SizedBox(height: 16),
            Text('暂无精华帖', style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => forumState.loadEssencePosts(),
      color: Colors.amber,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: forumState.essencePosts.length,
        itemBuilder: (context, index) {
          return _PostCard(post: forumState.essencePosts[index]);
        },
      ),
    );
  }

  /// 我的帖子
  Widget _buildMyPosts() {
    final forumState = ref.watch(forumProvider);
    if (forumState.posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.article_outlined, color: Colors.white54, size: 64),
            const SizedBox(height: 16),
            const Text('还没有发帖', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _createPost,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
              child: const Text('发布帖子', style: TextStyle(color: Color(0xFF1A1A2E))),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: forumState.posts.length,
      itemBuilder: (context, index) {
        return _PostCard(post: forumState.posts[index]);
      },
    );
  }

  /// 地区筛选
  void _showRegionFilter() {
    RegionPicker.show(context, initial: _filterRegion).then((region) {
      if (region != null) {
        setState(() => _filterRegion = region);
        // TODO: 后续改为按地区过滤 API 调用
        ref.read(forumProvider.notifier).loadPosts(refresh: true);
      } else {
        // 清除筛选
        if (_filterRegion != null) {
          setState(() => _filterRegion = null);
          ref.read(forumProvider.notifier).loadPosts(refresh: true);
        }
      }
    });
  }

  /// 搜索
  void _showSearch() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16213E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '搜索帖子...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF1A1A2E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (value) async {
                Navigator.pop(ctx);
                if (value.trim().isNotEmpty) {
                  final results = await ref.read(forumProvider.notifier).searchPosts(value.trim());
                  if (mounted) {
                    _showSearchResults(results);
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSearchResults(List<ForumPost> results) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16213E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Text('搜索结果', style: TextStyle(color: Colors.white, fontSize: 18)),
                  const Spacer(),
                  Text('${results.length} 条', style: const TextStyle(color: Colors.amber)),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('未找到相关帖子', style: TextStyle(color: Colors.white54)))
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: results.length,
                      itemBuilder: (ctx, index) => _PostCard(post: results[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 创建帖子
  void _createPost() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreatePostView()),
    );
  }

  // TODO: 个人空间功能待开启后取消注释并启用
  // /// 跳转到用户个人空间
  // void _goToUserSpace(int userId) {
  //   Navigator.push(
  //     context,
  //     MaterialPageRoute(
  //       builder: (context) => UserSpaceView(userId: userId.toString()),
  //     ),
  //   );
  // }
}

/// 帖子卡片
class _PostCard extends ConsumerWidget {
  final ForumPost post;

  const _PostCard({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      color: const Color(0xFF16213E),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PostDetailView(postId: post.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标签行
              Row(
                children: [
                  // 分类标签
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _getCategoryColor(post.category).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      post.categoryLabel,
                      style: TextStyle(color: _getCategoryColor(post.category), fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 精华标签
                  if (post.isEssence)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, color: Colors.amber, size: 12),
                          SizedBox(width: 2),
                          Text('精华', style: TextStyle(color: Colors.amber, fontSize: 11)),
                        ],
                      ),
                    ),
                  const Spacer(),
                  Text(post.timeAgo, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 12),
              // 标题
              Text(
                post.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              // 内容预览
              Text(
                post.content,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              // 作者信息 - 个人空间入口已隐藏（待后续开启）
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: Colors.amber,
                    backgroundImage: post.authorAvatar != null
                        ? NetworkImage('${ApiConfig.baseUrl}${post.authorAvatar}')
                        : null,
                    child: post.authorAvatar == null
                        ? Text(
                            post.authorNickname.isNotEmpty ? post.authorNickname[0] : '?',
                            style: const TextStyle(fontSize: 10, color: Color(0xFF1A1A2E)),
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    post.authorNickname,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  // TODO: 个人空间功能待开启后取消注释
                  // GestureDetector(
                  //   onTap: () => _goToUserSpace(post.authorId),
                  //   child: const Row(
                  //     children: [
                  //       SizedBox(width: 4),
                  //       Icon(Icons.chevron_right, color: Colors.white38, size: 14),
                  //     ],
                  //   ),
                  // ),
                  const Spacer(),
                  // 点赞
                  GestureDetector(
                    onTap: () => ref.read(forumProvider.notifier).toggleLike(post.id, 'POST'),
                    child: Row(
                      children: [
                        Icon(
                          post.isLiked ? Icons.favorite : Icons.favorite_border,
                          color: post.isLiked ? Colors.red : Colors.white38,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${post.likeCount}',
                          style: TextStyle(
                            color: post.isLiked ? Colors.red : Colors.white38,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // 评论
                  Row(
                    children: [
                      const Icon(Icons.chat_bubble_outline, color: Colors.white38, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${post.commentCount}',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  // 浏览
                  Row(
                    children: [
                      const Icon(Icons.visibility_outlined, color: Colors.white38, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${post.viewCount}',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'LIFE':
        return Colors.green;
      case 'TECH':
        return Colors.blue;
      case 'GAME':
        return Colors.purple;
      case 'ANNOUNCEMENT':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }
}
