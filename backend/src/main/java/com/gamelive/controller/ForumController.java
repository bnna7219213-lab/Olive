package com.gamelive.controller;

import com.gamelive.dto.request.CreateCommentRequest;
import com.gamelive.dto.request.CreatePostRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.CommentResponse;
import com.gamelive.dto.response.ForumPostResponse;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.ForumService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 论坛控制器
 */
@RestController
@RequestMapping("/api/forum")
@RequiredArgsConstructor
public class ForumController {

    private final ForumService forumService;
    private final CustomUserDetailsService userDetailsService;

    // ==================== 帖子相关接口 ====================

    /**
     * 获取帖子列表
     */
    @GetMapping("/posts")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getPosts(
            Authentication authentication,
            @RequestParam(required = false) String category,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Long userId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.getPosts(category, page, size, userId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    /**
     * 获取精华帖
     */
    @GetMapping("/posts/essence")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getEssencePosts(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Long userId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.getEssencePosts(page, size, userId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    /**
     * 搜索帖子
     */
    @GetMapping("/posts/search")
    public ResponseEntity<ApiResponse<Map<String, Object>>> searchPosts(
            Authentication authentication,
            @RequestParam String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Long userId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.searchPosts(keyword, page, size, userId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    /**
     * 获取帖子详情
     */
    @GetMapping("/posts/{postId}")
    public ResponseEntity<ApiResponse<ForumPostResponse>> getPost(
            Authentication authentication,
            @PathVariable Long postId) {

        Long userId = getCurrentUserId(authentication);
        try {
            ForumPostResponse post = forumService.getPost(postId, userId);
            if (post == null) {
                // P0-1：第一级拦截 → 伪装成帖子不存在，不暴露帖子存在性
                return ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(ApiResponse.error(404, "帖子不存在"));
            }
            return ResponseEntity.ok(ApiResponse.success(post));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 创建帖子
     */
    @PostMapping("/posts")
    public ResponseEntity<ApiResponse<ForumPostResponse>> createPost(
            Authentication authentication,
            @Valid @RequestBody CreatePostRequest request) {

        Long userId = getCurrentUserId(authentication);
        try {
            ForumPostResponse post = forumService.createPost(userId, request);
            return ResponseEntity.ok(ApiResponse.success("发帖成功", post));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 更新帖子
     */
    @PutMapping("/posts/{postId}")
    public ResponseEntity<ApiResponse<ForumPostResponse>> updatePost(
            Authentication authentication,
            @PathVariable Long postId,
            @RequestBody CreatePostRequest request) {

        Long userId = getCurrentUserId(authentication);
        try {
            ForumPostResponse post = forumService.updatePost(userId, postId, request);
            return ResponseEntity.ok(ApiResponse.success("更新成功", post));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 删除帖子
     */
    @DeleteMapping("/posts/{postId}")
    public ResponseEntity<ApiResponse<Void>> deletePost(
            Authentication authentication,
            @PathVariable Long postId) {

        Long userId = getCurrentUserId(authentication);
        try {
            forumService.deletePost(userId, postId);
            return ResponseEntity.ok(ApiResponse.success("删除成功", null));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 获取用户帖子列表
     */
    @GetMapping("/users/{userId}/posts")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getUserPosts(
            Authentication authentication,
            @PathVariable Long userId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Long currentUserId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.getUserPosts(userId, page, size, currentUserId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    /**
     * 获取用户收藏列表
     */
    @GetMapping("/users/me/collections")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getMyCollections(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Long userId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.getUserCollections(userId, page, size, userId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    // ==================== 评论相关接口 ====================

    /**
     * 获取评论列表
     */
    @GetMapping("/posts/{postId}/comments")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getComments(
            Authentication authentication,
            @PathVariable Long postId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {

        Long userId = getCurrentUserId(authentication);
        Map<String, Object> result = forumService.getComments(postId, page, size, userId);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    /**
     * 创建评论
     */
    @PostMapping("/posts/{postId}/comments")
    public ResponseEntity<ApiResponse<CommentResponse>> createComment(
            Authentication authentication,
            @PathVariable Long postId,
            @Valid @RequestBody CreateCommentRequest request) {

        Long userId = getCurrentUserId(authentication);
        try {
            CommentResponse comment = forumService.createComment(userId, postId, request);
            return ResponseEntity.ok(ApiResponse.success("评论成功", comment));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 删除评论
     */
    @DeleteMapping("/comments/{commentId}")
    public ResponseEntity<ApiResponse<Void>> deleteComment(
            Authentication authentication,
            @PathVariable Long commentId) {

        Long userId = getCurrentUserId(authentication);
        try {
            forumService.deleteComment(userId, commentId);
            return ResponseEntity.ok(ApiResponse.success("删除成功", null));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    // ==================== 互动接口 ====================

    /**
     * 点赞/取消点赞
     */
    @PostMapping("/like")
    public ResponseEntity<ApiResponse<Map<String, Object>>> toggleLike(
            Authentication authentication,
            @RequestParam Long targetId,
            @RequestParam String targetType) {

        Long userId = getCurrentUserId(authentication);
        try {
            boolean liked = forumService.toggleLike(userId, targetId, targetType);
            return ResponseEntity.ok(ApiResponse.success(
                    liked ? "点赞成功" : "已取消点赞",
                    Map.of("liked", liked)
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 收藏/取消收藏
     */
    @PostMapping("/collect")
    public ResponseEntity<ApiResponse<Map<String, Object>>> toggleCollect(
            Authentication authentication,
            @RequestParam Long postId) {

        Long userId = getCurrentUserId(authentication);
        try {
            boolean collected = forumService.toggleCollect(userId, postId);
            return ResponseEntity.ok(ApiResponse.success(
                    collected ? "收藏成功" : "已取消收藏",
                    Map.of("collected", collected)
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    // ==================== 辅助方法 ====================

    private Long getCurrentUserId(Authentication authentication) {
        if (authentication == null) {
            return null;
        }
        try {
            User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
            return user.getId();
        } catch (Exception e) {
            return null;
        }
    }
}
