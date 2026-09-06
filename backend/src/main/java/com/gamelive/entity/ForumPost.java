package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.time.LocalDateTime;

/**
 * 论坛帖子实体
 */
@Entity
@Table(name = "forum_posts", indexes = {
    @Index(name = "idx_post_user", columnList = "userId"),
    @Index(name = "idx_post_created", columnList = "createdAt"),
    @Index(name = "idx_post_category", columnList = "category")
})
@EntityListeners(AuditingEntityListener.class)
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ForumPost {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private Long userId;

    @Column(nullable = false, length = 200)
    private String title;

    @Column(columnDefinition = "TEXT")
    private String content;

    @Column(length = 50)
    private String category; // LIFE, TECH, GAME, TALK, ANNOUNCEMENT

    private String imageUrls; // JSON数组存储多张图片

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private PostStatus status = PostStatus.NORMAL;

    @Builder.Default
    private Integer viewCount = 0;

    @Builder.Default
    private Integer likeCount = 0;

    @Builder.Default
    private Integer commentCount = 0;

    private Integer reward; // 打赏金额，null表示关闭打赏

    @Builder.Default
    private Boolean isPinned = false; // 置顶

    @Builder.Default
    private Boolean isEssence = false; // 精华

    private Long lastCommentTime; // 最后评论时间，用于排序

    // ============================================================
    // 圈层字段（V5 迁移追加）
    // ============================================================

    /** 帖子所属圈 ID（null 表示公开帖子） */
    @Column(length = 64)
    private String circleId;

    /**
     * 帖子可见性：CIRCLE_ONLY / CIRCLE_MASK / PUBLIC
     */
    @Column(nullable = false, length = 20)
    @Builder.Default
    private String visibility = "PUBLIC";

    @CreatedDate
    private LocalDateTime createdAt;

    @LastModifiedDate
    private LocalDateTime updatedAt;

    public enum PostStatus {
        NORMAL,      // 正常
        DELETED,     // 已删除
        HIDDEN,      // 被隐藏
        PENDING      // 待审核
    }

    // 关联用户（非持久化字段）
    @Transient
    private User author;

    // 计算属性
    public boolean isRewardEnabled() {
        return reward != null && reward > 0;
    }

    public boolean isEditable() {
        return this.status == PostStatus.NORMAL || this.status == PostStatus.PENDING;
    }
}
