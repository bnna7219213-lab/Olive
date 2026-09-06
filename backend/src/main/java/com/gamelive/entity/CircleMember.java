package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import java.time.LocalDateTime;

/**
 * 圈成员实体 —— 记录用户与圈的归属关系
 */
@Entity
@Table(name = "circle_members",
    uniqueConstraints = @UniqueConstraint(
        name = "uk_circle_user",
        columnNames = {"circleId", "userId"}
    ),
    indexes = {
        @Index(name = "idx_user_circles",    columnList = "userId, isActive"),
        @Index(name = "idx_circle_members_ci", columnList = "circleId, isActive")
    })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CircleMember {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 64)
    private String circleId;

    @Column(nullable = false)
    private Long userId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    private MemberRole memberRole = MemberRole.MEMBER;

    @Column(nullable = false, updatable = false)
    private LocalDateTime joinTime;

    /** 邀请人用户 ID（NULL 表示主动申请加入） */
    private Long invitedBy;

    @Column(nullable = false)
    @Builder.Default
    private Boolean isActive = true;

    /** 圈层等级：1=最低级（新人默认），数字越大层级越高 */
    @Column(nullable = false)
    @Builder.Default
    private Integer tier = 1;

    @PrePersist
    protected void onCreate() {
        if (joinTime == null) joinTime = LocalDateTime.now();
    }

    // ============================================================
    // 枚举
    // ============================================================

    public enum MemberRole {
        /** 圈主 */
        OWNER,
        /** 管理员 */
        ADMIN,
        /** 普通成员 */
        MEMBER
    }
}
