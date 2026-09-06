/// 帖子详情页面
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/forum_provider.dart';
import '../../models/forum_model.dart';
import '../../core/api_config.dart';

/// 帖子详情页面
class PostDetailView extends ConsumerStatefulWidget {
  final int postId;

  const PostDetailView({super.key, required this.postId});

  @override
  ConsumerState<PostDetailView> createState() => _PostDetailViewState();
}

class _PostDetailViewState extends ConsumerState<PostDetailView> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();

  int? _replyToCommentId;
  int? _replyToUserId;
  String? _replyToNickname;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(forumProvider.notifier).loadPost(widget.postId);
      ref.read(forumProvider.notifier).loadComments(widget.postId);
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final forumState = ref.watch(forumProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('帖子详情', style: TextStyle(color: Colors.white)),
        actions: [
          Builder(
            builder: (context) {
              final post = forumState.currentPost;
              if (post == null) return const SizedBox();
              return Row(
                children: [
                  IconButton(
                    icon: Icon(
                      post.isCollected ? Icons.bookmark : Icons.bookmark_border,
                      color: post.isCollected ? Colors.amber : Colors.white,
                    ),
                    onPressed: () => ref.read(forumProvider.notifier).toggleCollect(post.id),
                  ),
                  IconButton(
                    icon: const Icon(Icons.share, color: Colors.white),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('分享功能开发中...')),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (forumState.isLoading && forumState.currentPost == null) {
            return const Center(child: CircularProgressIndicator(color: Colors.amber));
          }

          final post = forumState.currentPost;
          if (post == null) {
            return const Center(
              child: Text('帖子不存在或已被删除', style: TextStyle(color: Colors.white70)),
            );
          }

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(forumProvider.notifier).loadPost(widget.postId);
                    await ref.read(forumProvider.notifier).loadComments(widget.postId);
                  },
                  color: Colors.amber,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPostContent(post),
                        const SizedBox(height: 16),
                        _buildCommentsSection(forumState),
                      ],
                    ),
                  ),
                ),
              ),
              _buildCommentInput(),
            ],
          );
        },
      ),
    );
  }

  /// 帖子内容
  Widget _buildPostContent(ForumPost post) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标签
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                post.categoryLabel,
                style: const TextStyle(color: Colors.amber, fontSize: 12),
              ),
            ),
            const Spacer(),
            Text(post.timeAgo, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),
        // 标题
        Text(
          post.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        // 作者信息 - 个人空间入口已隐藏（待后续开启）
        Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Colors.amber,
              backgroundImage: post.authorAvatar != null
                  ? NetworkImage('${ApiConfig.baseUrl}${post.authorAvatar}')
                  : null,
              child: post.authorAvatar == null
                  ? Text(
                      post.authorNickname.isNotEmpty ? post.authorNickname[0] : '?',
                      style: const TextStyle(color: Color(0xFF1A1A2E), fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.authorNickname,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const Spacer(),
            Text(
              '${post.viewCount} 次浏览',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 20),
        // 内容
        Text(
          post.content,
          style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.6),
        ),
        const SizedBox(height: 20),
        // 互动按钮
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _InteractionButton(
              icon: post.isLiked ? Icons.favorite : Icons.favorite_border,
              label: '${post.likeCount} 点赞',
              color: post.isLiked ? Colors.red : Colors.white54,
              onTap: () => ref.read(forumProvider.notifier).toggleLike(post.id, 'POST'),
            ),
            _InteractionButton(
              icon: Icons.chat_bubble_outline,
              label: '${post.commentCount} 评论',
              color: Colors.white54,
              onTap: () => _commentFocusNode.requestFocus(),
            ),
          ],
        ),
        const Divider(color: Colors.white12, height: 32),
      ],
    );
  }

  /// 评论区域
  Widget _buildCommentsSection(ForumProvider forumProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '评论',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (forumProvider.comments.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('还没有评论，快来抢沙发~', style: TextStyle(color: Colors.white54)),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: forumProvider.comments.length,
            itemBuilder: (context, index) {
              return _CommentCard(
                comment: forumProvider.comments[index],
                onReply: _onReply,
              );
            },
          ),
      ],
    );
  }

  /// 评论输入框
  Widget _buildCommentInput() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF16213E),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 回复提示
          if (_replyToNickname != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Text(
                    '回复 @$_replyToNickname',
                    style: const TextStyle(color: Colors.amber, fontSize: 12),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _cancelReply,
                    child: const Icon(Icons.close, color: Colors.amber, size: 16),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  focusNode: _commentFocusNode,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: _replyToNickname != null ? '回复 @$_replyToNickname...' : '写评论...',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF1A1A2E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  maxLines: 3,
                  minLines: 1,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.send, color: Colors.amber),
                onPressed: _submitComment,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onReply(PostComment comment) {
    setState(() {
      _replyToCommentId = comment.id;
      _replyToUserId = comment.userId;
      _replyToNickname = comment.authorNickname;
    });
    _commentFocusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyToCommentId = null;
      _replyToUserId = null;
      _replyToNickname = null;
    });
    _commentController.clear();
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

  Future<void> _submitComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    final comment = await ref.read(forumProvider.notifier).createComment(
          widget.postId,
          content,
          parentId: _replyToCommentId,
          replyToUserId: _replyToUserId,
        );

    if (comment != null && mounted) {
      _commentController.clear();
      _cancelReply();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('评论成功'), backgroundColor: Colors.green),
      );
    }
  }
}

/// 互动按钮
class _InteractionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _InteractionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: color, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// 评论卡片
class _CommentCard extends ConsumerWidget {
  final PostComment comment;
  final void Function(PostComment) onReply;

  const _CommentCard({
    required this.comment,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Colors.amber,
                backgroundImage: comment.authorAvatar != null
                    ? NetworkImage('${ApiConfig.baseUrl}${comment.authorAvatar}')
                    : null,
                child: comment.authorAvatar == null
                    ? Text(
                        comment.authorNickname.isNotEmpty ? comment.authorNickname[0] : '?',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF1A1A2E)),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          comment.authorNickname,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(width: 8),
                        Text(comment.timeAgo, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // 回复内容
                    if (comment.replyToNickname != null)
                      Text(
                        '回复 @${comment.replyToNickname}',
                        style: const TextStyle(color: Colors.amber, fontSize: 12),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      comment.content,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    // 操作按钮
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => ref.read(forumProvider.notifier).toggleLike(comment.id, 'COMMENT'),
                          child: Row(
                            children: [
                              Icon(
                                comment.isLiked ? Icons.favorite : Icons.favorite_border,
                                color: comment.isLiked ? Colors.red : Colors.white38,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${comment.likeCount}',
                                style: const TextStyle(color: Colors.white38, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        GestureDetector(
                          onTap: () => onReply(comment),
                          child: const Row(
                            children: [
                              Icon(Icons.reply, color: Colors.white38, size: 16),
                              SizedBox(width: 4),
                              Text('回复', style: TextStyle(color: Colors.white38, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          // 子评论
          if (comment.replies.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(left: 42, top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: comment.replies.map((reply) => _buildReply(reply)).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReply(PostComment reply) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Colors.grey,
            child: Text(
              reply.authorNickname.isNotEmpty ? reply.authorNickname[0] : '?',
              style: const TextStyle(fontSize: 8, color: Colors.white),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${reply.authorNickname}${reply.replyToNickname != null ? ' 回复 @${reply.replyToNickname}' : ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(reply.content, style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
