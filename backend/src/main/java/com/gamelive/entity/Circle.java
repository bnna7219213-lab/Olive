package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * 圈实体 —— Olive 的核心可见性边界单元
 * O 即圈之意：圈内成员互相可见，圈与圈之间天然隔离
 */
@Entity
@Table(name = "circles",
    indexes = {
        @Index(name = "idx_circle_owner", columnList = "ownerId"),
        @Index(name = "idx_circle_type",  columnList = "circleType"),
        @Index(name = "idx_circle_active", columnList = "isActive")
    })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class Circle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String circleId;           // 业务圈 ID（如 CIR_20250101_001）

    @Column(nullable = false, length = 128)
    private String name;

    @Column(length = 500)
    private String description;

    @Column(nullable = false)
    private Long ownerId;              // 圈主用户 ID

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    private CircleType circleType = CircleType.PRIVATE;

    @Column(nullable = false)
    @Builder.Default
    private Integer maxMembers = 500;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    private InviteMode inviteMode = InviteMode.INVITE_ONLY;

    @Column(length = 255)
    private String avatar;

    /** 圈标签（JSON 数组字符串，如 '["游戏","王者荣耀"]'） */
    @Column(columnDefinition = "JSON")
    private String tags;

    @Column(nullable = false)
    @Builder.Default
    private Boolean isActive = true;

    /** 被合并到哪个圈（合并后记录） */
    @Column(length = 64)
    private String mergedInto;

    /** 圈当前信息保密层级：圈内最高可见层数。新人默认 tier=1 只能看到当前圈信息 */
    @Column(nullable = false)
    @Builder.Default
    private Integer currentInfoTier = 1;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @Column(nullable = false)
    private LocalDateTime updateTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
        updateTime = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        updateTime = LocalDateTime.now();
    }

    // ============================================================
    // 枚举定义
    // ============================================================

    /**
     * 圈类型 —— 决定圈外用户的默认可见性
     */
    public enum CircleType {
        /** 私密圈：第一级拦截，圈外完全不可见 */
        PRIVATE,
        /** 半公开圈：第二级拦截，圈外可感知但不可查看内容（CIRCLE_MASK） */
        SEMI,
        /** 公开圈：无圈层限制，官方/公共空间 */
        PUBLIC
    }

    /**
     * 加入方式
     */
    public enum InviteMode {
        /** 仅邀请：只有被邀请才能加入 */
        INVITE_ONLY,
        /** 申请制：用户可申请，圈主/管理员审批 */
        APPLY,
        /** 开放：任何人可直接加入 */
        OPEN
    }
}
