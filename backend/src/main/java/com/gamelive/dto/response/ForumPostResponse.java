package com.gamelive.dto.response;

import com.gamelive.entity.ForumPost;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 论坛帖子响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ForumPostResponse {

    private Long id;
    private Long userId;
    private String authorNickname;
    private String authorAvatar;
    private String title;
    private String content;
    private String category;
    private List<String> imageUrls;
    private String status;
    private Integer viewCount;
    private Integer likeCount;
    private Integer commentCount;
    private Integer reward;
    private Boolean isPinned;
    private Boolean isEssence;
    private Boolean isLiked; // 当前用户是否点赞
    private Boolean isCollected; // 当前用户是否收藏
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    // ============================================================
    // 圈层字段（V5）
    // ============================================================

    /** 帖子所属圈 ID（null = 公开帖子） */
    private String circleId;

    /** 可见性级别：CIRCLE_ONLY / CIRCLE_MASK / PUBLIC */
    private String visibility;

    /** 是否被遮罩脱敏 */
    @Builder.Default
    private Boolean masked = false;

    /** 遮罩原因 */
    private String maskReason;

    public static ForumPostResponse fromEntity(ForumPost post) {
        return ForumPostResponse.builder()
                .id(post.getId())
                .userId(post.getUserId())
                .authorNickname(post.getAuthor() != null ? post.getAuthor().getNickname() : "未知用户")
                .authorAvatar(post.getAuthor() != null ? post.getAuthor().getAvatar() : null)
                .title(post.getTitle())
                .content(post.getContent())
                .category(post.getCategory())
                .imageUrls(parseImageUrls(post.getImageUrls()))
                .status(post.getStatus().name())
                .viewCount(post.getViewCount())
                .likeCount(post.getLikeCount())
                .commentCount(post.getCommentCount())
                .reward(post.getReward())
                .isPinned(post.getIsPinned())
                .isEssence(post.getIsEssence())
                .isLiked(false)
                .isCollected(false)
                .createdAt(post.getCreatedAt())
                .updatedAt(post.getUpdatedAt())
                .circleId(post.getCircleId())
                .visibility(post.getVisibility())
                .masked(false)
                .build();
    }

    public ForumPostResponse withAuthor(String nickname, String avatar) {
        this.authorNickname = nickname;
        this.authorAvatar = avatar;
        return this;
    }

    public ForumPostResponse withLikeStatus(boolean isLiked) {
        this.isLiked = isLiked;
        return this;
    }

    public ForumPostResponse withCollectStatus(boolean isCollected) {
        this.isCollected = isCollected;
        return this;
    }

    private static List<String> parseImageUrls(String json) {
        if (json == null || json.isEmpty()) {
            return List.of();
        }
        try {
            // 简单解析JSON数组
            return List.of(json.replaceAll("[", "").replaceAll("]", "").replaceAll("\"", "").split(","));
        } catch (Exception e) {
            return List.of();
        }
    }
}
