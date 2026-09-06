package com.gamelive.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.gamelive.circle.CircleContext;
import com.gamelive.dto.request.CreateCommentRequest;
import com.gamelive.dto.request.CreatePostRequest;
import com.gamelive.dto.response.CommentResponse;
import com.gamelive.dto.response.ForumPostResponse;
import com.gamelive.entity.*;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;
import java.util.stream.Collectors;

/**
 * 论坛服务
 *
 * <p>P0-1：接入圈层三级可见性拦截。列表接口统一"先过滤再分页"，
 * 保证 totalElements 不掺被拦截的帖子。</p>
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class ForumService {

    private final ForumPostRepository postRepository;
    private final PostCommentRepository commentRepository;
    private final PostLikeRepository likeRepository;
    private final PostCollectionRepository collectionRepository;
    private final UserRepository userRepository;
    private final ObjectMapper objectMapper;

    /**
     * 获取帖子列表
     */
    public Map<String, Object> getPosts(String category, int page, int size, Long currentUserId) {
        List<ForumPost> all = (category != null && !category.isEmpty() && !category.equals("ALL"))
                ? postRepository.findByCategoryAndStatusOrderByIsPinnedDescCreatedAtDesc(
                        category, ForumPost.PostStatus.NORMAL)
                : postRepository.findByStatusOrderByIsPinnedDescCreatedAtDesc(
                        ForumPost.PostStatus.NORMAL);

        List<ForumPostResponse> visible = filterVisible(all, currentUserId);
        return toPagedResult(visible, page, size, true);
    }

    /**
     * 获取精华帖
     */
    public Map<String, Object> getEssencePosts(int page, int size, Long currentUserId) {
        List<ForumPost> all = postRepository.findByIsEssenceTrueAndStatusOrderByCreatedAtDesc(
                ForumPost.PostStatus.NORMAL);

        List<ForumPostResponse> visible = filterVisible(all, currentUserId);
        return toPagedResult(visible, page, size, false);
    }

    /**
     * 搜索帖子
     */
    public Map<String, Object> searchPosts(String keyword, int page, int size, Long currentUserId) {
        List<ForumPost> all = postRepository.searchPostsAll(keyword);

        List<ForumPostResponse> visible = filterVisible(all, currentUserId);
        return toPagedResult(visible, page, size, false);
    }

    /**
     * 获取帖子详情
     *
     * <p>P0-1：CIRCLE_ONLY + 圈外 → 返回 null（调用方转 404，伪装成帖子不存在）；
     * CIRCLE_MASK + 圈外 → 返回遮罩 VO。</p>
     */
    @Transactional
    public ForumPostResponse getPost(Long postId, Long currentUserId) {
        ForumPost post = postRepository.findById(postId)
                .orElseThrow(() -> new RuntimeException("帖子不存在"));

        if (!isPostVisibleTo(post, currentUserId)) {
            return null;
        }

        // 增加浏览数（仅对真正可见的帖子计数）
        postRepository.incrementViewCount(postId);

        ForumPostResponse response = toPostResponse(post, currentUserId);
        return needsMask(post, currentUserId) ? maskPostResponse(response) : response;
    }

    /**
     * 创建帖子
     */
    @Transactional
    public ForumPostResponse createPost(Long userId, CreatePostRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        ForumPost post = ForumPost.builder()
                .userId(userId)
                .title(request.getTitle())
                .content(request.getContent())
                .category(request.getCategory() != null ? request.getCategory() : "TALK")
                .imageUrls(toJson(request.getImageUrls()))
                .reward(request.getReward())
                .status(ForumPost.PostStatus.NORMAL)
                .viewCount(0)
                .likeCount(0)
                .commentCount(0)
                .isPinned(false)
                .isEssence(false)
                .build();

        post = postRepository.save(post);
        post.setAuthor(user);

        log.info("Post created: {} by user: {}", post.getId(), userId);
        return toPostResponse(post, userId);
    }

    /**
     * 更新帖子
     */
    @Transactional
    public ForumPostResponse updatePost(Long userId, Long postId, CreatePostRequest request) {
        ForumPost post = postRepository.findById(postId)
                .orElseThrow(() -> new RuntimeException("帖子不存在"));

        // 检查权限
        if (!post.getUserId().equals(userId)) {
            throw new RuntimeException("无权修改此帖子");
        }

        if (!post.isEditable()) {
            throw new RuntimeException("此帖子无法编辑");
        }

        if (request.getTitle() != null) {
            post.setTitle(request.getTitle());
        }
        if (request.getContent() != null) {
            post.setContent(request.getContent());
        }
        if (request.getCategory() != null) {
            post.setCategory(request.getCategory());
        }
        if (request.getImageUrls() != null) {
            post.setImageUrls(toJson(request.getImageUrls()));
        }
        if (request.getReward() != null) {
            post.setReward(request.getReward());
        }

        post = postRepository.save(post);
        return toPostResponse(post, userId);
    }

    /**
     * 删除帖子
     */
    @Transactional
    public void deletePost(Long userId, Long postId) {
        ForumPost post = postRepository.findById(postId)
                .orElseThrow(() -> new RuntimeException("帖子不存在"));

        // 检查权限（仅作者或管理员可删除）
        if (!post.getUserId().equals(userId)) {
            throw new RuntimeException("无权删除此帖子");
        }

        post.setStatus(ForumPost.PostStatus.DELETED);
        postRepository.save(post);
        log.info("Post deleted: {} by user: {}", postId, userId);
    }

    /**
     * 获取用户帖子列表
     */
    public Map<String, Object> getUserPosts(Long userId, int page, int size, Long currentUserId) {
        List<ForumPost> all = postRepository.findByUserIdAndStatusOrderByCreatedAtDesc(
                userId, ForumPost.PostStatus.NORMAL);

        List<ForumPostResponse> visible = filterVisible(all, currentUserId);
        return toPagedResult(visible, page, size, false);
    }

    /**
     * 获取评论列表
     *
     * <p>P0-1：受限帖子的评论同样不可见，且不暴露帖子存在性（返回空列表）。</p>
     */
    public Map<String, Object> getComments(Long postId, int page, int size, Long currentUserId) {
        ForumPost post = postRepository.findById(postId).orElse(null);
        if (post != null && !isPostVisibleTo(post, currentUserId)) {
            Map<String, Object> empty = new LinkedHashMap<>();
            empty.put("comments", List.of());
            empty.put("page", page);
            empty.put("size", size);
            empty.put("totalElements", 0L);
            empty.put("totalPages", 0L);
            return empty;
        }

        Pageable pageable = PageRequest.of(page, size);
        Page<PostComment> commentPage = commentRepository.findByPostIdAndParentIdIsNullAndStatusOrderByCreatedAtAsc(
                postId, PostComment.CommentStatus.NORMAL, pageable);

        List<CommentResponse> responses = commentPage.getContent().stream()
                .map(comment -> toCommentResponse(comment, currentUserId))
                .collect(Collectors.toList());

        // 批量获取子评论
        List<Long> parentIds = responses.stream().map(CommentResponse::getId).collect(Collectors.toList());
        if (!parentIds.isEmpty()) {
            List<PostComment> childComments = commentRepository.findByParentIds(parentIds);
            Map<Long, List<CommentResponse>> childMap = childComments.stream()
                    .map(c -> toCommentResponse(c, currentUserId))
                    .collect(Collectors.groupingBy(CommentResponse::getParentId));

            for (CommentResponse parent : responses) {
                parent.setReplies(childMap.getOrDefault(parent.getId(), List.of()));
            }
        }

        return Map.of(
                "comments", responses,
                "page", page,
                "size", size,
                "totalElements", commentPage.getTotalElements(),
                "totalPages", commentPage.getTotalPages()
        );
    }

    /**
     * 创建评论
     */
    @Transactional
    public CommentResponse createComment(Long userId, Long postId, CreateCommentRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        ForumPost post = postRepository.findById(postId)
                .orElseThrow(() -> new RuntimeException("帖子不存在"));

        // P0-1：圈外用户不能通过评论端点间接访问圈内帖子
        if (!isPostVisibleTo(post, userId)) {
            throw new RuntimeException("无法评论该帖子");
        }

        PostComment comment = PostComment.builder()
                .postId(postId)
                .userId(userId)
                .parentId(request.getParentId())
                .replyToUserId(request.getReplyToUserId())
                .content(request.getContent())
                .status(PostComment.CommentStatus.NORMAL)
                .likeCount(0)
                .build();

        comment = commentRepository.save(comment);
        comment.setAuthor(user);

        // 增加帖子评论数
        postRepository.incrementCommentCount(postId, System.currentTimeMillis());

        log.info("Comment created: {} on post: {} by user: {}", comment.getId(), postId, userId);
        return toCommentResponse(comment, userId);
    }

    /**
     * 删除评论
     */
    @Transactional
    public void deleteComment(Long userId, Long commentId) {
        PostComment comment = commentRepository.findById(commentId)
                .orElseThrow(() -> new RuntimeException("评论不存在"));

        if (!comment.getUserId().equals(userId)) {
            throw new RuntimeException("无权删除此评论");
        }

        comment.setStatus(PostComment.CommentStatus.DELETED);
        commentRepository.save(comment);

        // 减少帖子评论数
        postRepository.decrementCommentCount(comment.getPostId());

        log.info("Comment deleted: {} by user: {}", commentId, userId);
    }

    /**
     * 点赞/取消点赞
     */
    @Transactional
    public boolean toggleLike(Long userId, Long targetId, String targetType) {
        PostLike.LikeTargetType type = PostLike.LikeTargetType.valueOf(targetType.toUpperCase());

        if (type == PostLike.LikeTargetType.POST) {
            ForumPost post = postRepository.findById(targetId).orElse(null);
            if (post != null && !isPostVisibleTo(post, userId)) {
                throw new RuntimeException("无法操作该帖子");
            }
        }

        Optional<PostLike> existingLike = likeRepository.findByUserIdAndTargetIdAndTargetType(userId, targetId, type);

        if (existingLike.isPresent()) {
            // 取消点赞
            likeRepository.delete(existingLike.get());
            if (type == PostLike.LikeTargetType.POST) {
                postRepository.decrementLikeCount(targetId);
            } else {
                commentRepository.decrementLikeCount(targetId);
            }
            log.info("Like removed: {} on {} by user: {}", targetId, targetType, userId);
            return false;
        } else {
            // 添加点赞
            PostLike like = PostLike.builder()
                    .userId(userId)
                    .targetId(targetId)
                    .targetType(type)
                    .build();
            likeRepository.save(like);
            if (type == PostLike.LikeTargetType.POST) {
                postRepository.incrementLikeCount(targetId);
            } else {
                commentRepository.incrementLikeCount(targetId);
            }
            log.info("Like added: {} on {} by user: {}", targetId, targetType, userId);
            return true;
        }
    }

    /**
     * 收藏/取消收藏
     */
    @Transactional
    public boolean toggleCollect(Long userId, Long postId) {
        ForumPost post = postRepository.findById(postId)
                .orElseThrow(() -> new RuntimeException("帖子不存在"));
        if (!isPostVisibleTo(post, userId)) {
            throw new RuntimeException("无法操作该帖子");
        }

        Optional<PostCollection> existing = collectionRepository.findByUserIdAndPostId(userId, postId);

        if (existing.isPresent()) {
            // 取消收藏
            collectionRepository.delete(existing.get());
            log.info("Collection removed: {} by user: {}", postId, userId);
            return false;
        } else {
            // 添加收藏
            PostCollection collection = PostCollection.builder()
                    .userId(userId)
                    .postId(postId)
                    .build();
            collectionRepository.save(collection);
            log.info("Collection added: {} by user: {}", postId, userId);
            return true;
        }
    }

    /**
     * 获取用户收藏列表
     */
    public Map<String, Object> getUserCollections(Long userId, int page, int size, Long currentUserId) {
        Pageable pageable = PageRequest.of(page, size);
        Page<PostCollection> collectionPage = collectionRepository.findByUserIdOrderByCreatedAtDesc(userId, pageable);

        List<Long> postIds = collectionPage.getContent().stream()
                .map(PostCollection::getPostId)
                .collect(Collectors.toList());

        List<ForumPostResponse> posts = new ArrayList<>();
        if (!postIds.isEmpty()) {
            posts = postRepository.findAllById(postIds).stream()
                    .map(post -> toPostResponse(post, currentUserId))
                    .collect(Collectors.toList());
        }

        return Map.of(
                "posts", posts,
                "page", page,
                "size", size,
                "totalElements", collectionPage.getTotalElements(),
                "totalPages", collectionPage.getTotalPages()
        );
    }

    // ==================== 私有方法 ====================

    private ForumPostResponse toPostResponse(ForumPost post, Long currentUserId) {
        // 加载作者信息
        if (post.getAuthor() == null) {
            userRepository.findById(post.getUserId()).ifPresent(post::setAuthor);
        }

        ForumPostResponse response = ForumPostResponse.fromEntity(post);

        // 检查点赞状态
        if (currentUserId != null) {
            boolean isLiked = likeRepository.existsByUserIdAndTargetIdAndTargetType(
                    currentUserId, post.getId(), PostLike.LikeTargetType.POST);
            boolean isCollected = collectionRepository.existsByUserIdAndPostId(currentUserId, post.getId());
            response.setIsLiked(isLiked);
            response.setIsCollected(isCollected);
        }

        return response;
    }

    private CommentResponse toCommentResponse(PostComment comment, Long currentUserId) {
        // 加载用户信息
        if (comment.getAuthor() == null) {
            userRepository.findById(comment.getUserId()).ifPresent(comment::setAuthor);
        }
        if (comment.getReplyToUserId() != null && comment.getReplyToUser() == null) {
            userRepository.findById(comment.getReplyToUserId()).ifPresent(comment::setReplyToUser);
        }

        CommentResponse response = CommentResponse.fromEntity(comment);

        // 检查点赞状态
        if (currentUserId != null) {
            boolean isLiked = likeRepository.existsByUserIdAndTargetIdAndTargetType(
                    currentUserId, comment.getId(), PostLike.LikeTargetType.COMMENT);
            response.setIsLiked(isLiked);
        }

        return response;
    }

    private String toJson(List<String> list) {
        if (list == null || list.isEmpty()) {
            return "[]";
        }
        try {
            return objectMapper.writeValueAsString(list);
        } catch (JsonProcessingException e) {
            return "[]";
        }
    }

    // ============================================================
    // 圈层三级可见性拦截（P0-1，论坛侧唯一入口）
    // ============================================================

    /**
     * 判断当前用户是否能看到该帖子（含第一级拦截判定）。
     *
     * <p>作者本人始终可见，避免作者自己的圈内帖对自己隐身。</p>
     *
     * @return false 表示第一级拦截（CIRCLE_ONLY + 圈外），调用方应伪装成不存在
     */
    private boolean isPostVisibleTo(ForumPost post, Long currentUserId) {
        if (currentUserId != null && currentUserId.equals(post.getUserId())) {
            return true;
        }
        String cid = post.getCircleId();
        String vis = post.getVisibility();
        if (cid == null || vis == null || "PUBLIC".equals(vis)) {
            return true;
        }
        if (CircleContext.isGlobal()) {
            return true;
        }
        if (CircleContext.isIsolated()) {
            return false;
        }
        if (CircleContext.isInCircle(cid)) {
            return true;
        }
        // CIRCLE_MASK → 可见但需遮罩；CIRCLE_ONLY → 不可见
        return "CIRCLE_MASK".equals(vis);
    }

    /**
     * 判断该帖子对当前用户是否需要遮罩（第二级拦截）。
     */
    private boolean needsMask(ForumPost post, Long currentUserId) {
        if (currentUserId != null && currentUserId.equals(post.getUserId())) {
            return false;
        }
        if (CircleContext.isGlobal()) {
            return false;
        }
        String cid = post.getCircleId();
        String vis = post.getVisibility();
        if (cid == null || vis == null) {
            return false;
        }
        return "CIRCLE_MASK".equals(vis) && !CircleContext.isInCircle(cid);
    }

    /**
     * 对帖子列表应用三级拦截，并转成 VO。
     *
     * <p>顺序：先剔除第一级拦截的帖子，再转 VO，最后对第二级拦截的遮罩。
     * 调用方拿到的列表长度即可直接作为 totalElements。</p>
     */
    private List<ForumPostResponse> filterVisible(List<ForumPost> posts, Long currentUserId) {
        List<ForumPost> visible = posts.stream()
                .filter(post -> isPostVisibleTo(post, currentUserId))
                .collect(Collectors.toList());

        return visible.stream()
                .map(post -> {
                    ForumPostResponse response = toPostResponse(post, currentUserId);
                    return needsMask(post, currentUserId) ? maskPostResponse(response) : response;
                })
                .collect(Collectors.toList());
    }

    /**
     * 将已过滤的 VO 列表切页并组装分页元数据。
     *
     * <p>过滤发生在分页之前，因此 totalElements/totalPages 只统计当前用户可见的帖子，
     * 客户端分页计算不会错乱。</p>
     */
    private Map<String, Object> toPagedResult(List<ForumPostResponse> visible, int page, int size,
                                               boolean includeHasNext) {
        long totalElements = visible.size();
        long totalPages = size > 0 ? (totalElements + size - 1) / size : 0;

        int fromIndex = Math.min(page * size, visible.size());
        int toIndex = Math.min(fromIndex + size, visible.size());

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("posts", visible.subList(fromIndex, toIndex));
        result.put("page", page);
        result.put("size", size);
        result.put("totalElements", totalElements);
        result.put("totalPages", totalPages);
        if (includeHasNext) {
            result.put("hasNext", page * size < totalElements);
        }
        return result;
    }

    /**
     * 遮罩帖子：隐藏内容与归属信息。
     *
     * <p>P0-1 修正（M6）：原先带出 {@code circleId} 与 {@code visibility}，
     * 等于把圈的内部标识和可见性策略暴露给圈外用户。现在只保留 id 与时间。</p>
     */
    private ForumPostResponse maskPostResponse(ForumPostResponse p) {
        ForumPostResponse masked = new ForumPostResponse();
        masked.setId(p.getId());
        masked.setTitle("🔒 仅圈内可见");
        masked.setMasked(true);
        masked.setMaskReason("CIRCLE_MASK");
        masked.setCreatedAt(p.getCreatedAt());
        // 故意不暴露：content / imageUrls / circleId / visibility / authorNickname /
        // authorAvatar / viewCount / likeCount / commentCount / reward
        return masked;
    }
}
