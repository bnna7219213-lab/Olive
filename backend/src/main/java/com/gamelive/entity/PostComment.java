package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.time.LocalDateTime;

/**
 * 帖子评论实体
 */
@Entity
@Table(name = "post_comments", indexes = {
    @Index(name = "idx_comment_post", columnList = "postId"),
    @Index(name = "idx_comment_user", columnList = "userId"),
    @Index(name = "idx_comment_parent", columnList = "parentId")
})
@EntityListeners(AuditingEntityListener.class)
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PostComment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private Long postId;

    @Column(nullable = false)
    private Long userId;

    private Long parentId; // 父评论ID，用于回复

    private Long replyToUserId; // 回复的用户ID

    @Column(columnDefinition = "TEXT", nullable = false)
    private String content;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private CommentStatus status = CommentStatus.NORMAL;

    @Builder.Default
    private Integer likeCount = 0;

    @CreatedDate
    private LocalDateTime createdAt;

    public enum CommentStatus {
        NORMAL,
        DELETED,
        HIDDEN
    }

    // 关联用户（非持久化字段）
    @Transient
    private User author;

    @Transient
    private User replyToUser;
}
