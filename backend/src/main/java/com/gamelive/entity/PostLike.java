package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.time.LocalDateTime;

/**
 * 帖子/评论点赞实体
 */
@Entity
@Table(name = "post_likes", indexes = {
    @Index(name = "idx_like_post", columnList = "targetId, targetType", unique = true),
    @Index(name = "idx_like_user", columnList = "userId")
})
@EntityListeners(AuditingEntityListener.class)
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PostLike {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private Long userId;

    @Column(nullable = false)
    private Long targetId; // 帖子或评论ID

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private LikeTargetType targetType; // POST 或 COMMENT

    @CreatedDate
    private LocalDateTime createdAt;

    public enum LikeTargetType {
        POST,
        COMMENT
    }
}
