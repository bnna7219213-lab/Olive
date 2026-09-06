/// 咖梩列表页 - 展示我的咖梩和发现咖梩
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/circle_model.dart';
import '../../providers/circle_provider.dart';
import 'create_circle_view.dart';
import 'circle_detail_view.dart';

class CircleListView extends ConsumerStatefulWidget {
  const CircleListView({super.key});

  @override
  ConsumerState<CircleListView> createState() => _CircleListViewState();
}

class _CircleListViewState extends ConsumerState<CircleListView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // 初始加载我的咖梩列表
    Future.microtask(() {
      ref.read(circleProvider.notifier).loadMyCircles();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的咖梩', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
            onPressed: () => _navigateToCreate(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF6366F1),
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(text: '我的咖梩'),
            Tab(text: '发现'),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
          ),
        ),
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildMyCirclesTab(state),
            _buildDiscoverTab(state),
          ],
        ),
      ),
    );
  }

  /// 我的咖梩 Tab
  Widget _buildMyCirclesTab(CircleNotifier state) {
    if (state.isLoading && state.myCircles.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.myCircles.isEmpty) {
      return _buildEmptyState(
        icon: Icons.group_add,
        title: '还没有加入任何咖梩',
        subtitle: '创建或加入一个咖梩，开始你的社交之旅',
        buttonText: '创建咖梩',
        onPressed: () => _navigateToCreate(context),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(circleProvider.notifier).loadMyCircles(),
      color: const Color(0xFF6366F1),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: state.myCircles.length,
        itemBuilder: (context, index) {
          return _CircleCard(
            circle: state.myCircles[index],
            onTap: () => _navigateToDetail(context, state.myCircles[index]),
          );
        },
      ),
    );
  }

  /// 发现 Tab
  Widget _buildDiscoverTab(CircleNotifier state) {
    return Column(
      children: [
        // 搜索栏
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: '搜索咖梩...',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon:
                  const Icon(Icons.search, color: Colors.white54),
              suffixIcon: state.searchKeyword.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: Colors.white54),
                      onPressed: () => ref
                          .read(circleProvider.notifier)
                          .searchCircles(''),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: Color(0xFF6366F1)),
              ),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (keyword) =>
                ref.read(circleProvider.notifier).searchCircles(keyword),
          ),
        ),

        // 搜索结果
        if (state.isLoading && state.searchKeyword.isNotEmpty)
          const Expanded(
              child: Center(child: CircularProgressIndicator()))
        else if (state.searchKeyword.isEmpty)
          _buildEmptyState(
            icon: Icons.explore,
            title: '发现有趣的咖梩',
            subtitle: '输入关键字搜索你感兴趣的咖梩',
          )
        else if (state.searchResults.isEmpty)
          _buildEmptyState(
            icon: Icons.search_off,
            title: '没有找到匹配的咖梩',
            subtitle: '试试其他关键字吧',
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: state.searchResults.length,
              itemBuilder: (context, index) {
                return _CircleCard(
                  circle: state.searchResults[index],
                  onTap: () => _navigateToDetail(
                      context, state.searchResults[index]),
                );
              },
            ),
          ),
      ],
    );
  }

  /// 空状态
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: Colors.white24),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 18,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 14)),
            if (buttonText != null && onPressed != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(buttonText),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _navigateToCreate(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateCircleView()),
    );
  }

  void _navigateToDetail(BuildContext context, Circle circle) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CircleDetailView(circleId: circle.id),
      ),
    );
  }
}

/// 咖梩卡片组件
class _CircleCard extends StatelessWidget {
  final Circle circle;
  final VoidCallback onTap;

  const _CircleCard({required this.circle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = _getCircleGradient(circle.type);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: colors[0].withAlpha((0.3 * 255).toInt()),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // 头像或图标
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha((0.2 * 255).toInt()),
                borderRadius: BorderRadius.circular(14),
              ),
              child: circle.avatar != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(circle.avatar!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                                circle.type.icon,
                                color: Colors.white,
                                size: 28,
                              )),
                    )
                  : Icon(circle.type.icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 14),
            // 信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        circle.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(width: 8),
                      // 角色标签
                      if (circle.isJoined && circle.role != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: circle.role!.color
                                .withAlpha((0.2 * 255).toInt()),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            circle.role!.label,
                            style: TextStyle(
                              color: circle.role!.color,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    circle.description ?? circle.type.description,
                    style: TextStyle(
                      color: Colors.white.withAlpha((0.7 * 255).toInt()),
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.people_outline,
                          size: 14, color: Colors.white54),
                      const SizedBox(width: 4),
                      Text(
                        '${circle.memberCount}/${circle.maxMembers}',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 11),
                      ),
                      if (circle.tags.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        ...circle.tags.take(2).map((tag) => Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Text(
                                '#$tag',
                                style: TextStyle(
                                  color: Colors.white.withAlpha((0.5 * 255).toInt()),
                                  fontSize: 11,
                                ),
                              ),
                            )),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // 箭头
            Icon(Icons.chevron_right,
                color: Colors.white.withAlpha((0.4 * 255).toInt())),
          ],
        ),
      ),
    );
  }

  List<Color> _getCircleGradient(CircleType type) {
    switch (type) {
      case CircleType.public:
        return const [Color(0xFF6366F1), Color(0xFF8B5CF6)];
      case CircleType.semi:
        return const [Color(0xFF3B82F6), Color(0xFF06B6D4)];
      case CircleType.private:
        return const [Color(0xFFEF4444), Color(0xFFF97316)];
    }
  }
}
