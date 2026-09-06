package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "rooms")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class Room {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String roomId;  // 房间唯一标识符

    @Column(nullable = false, length = 128)
    private String name;

    @Column(length = 500)
    private String description;

    @Column(length = 255)
    private String coverImage;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "anchor_id", nullable = false)
    private User anchor;  // 房主/主播

    @Column(nullable = false)
    @Builder.Default
    private Integer maxSeats = 8;  // 最大麦位数

    @Column(nullable = false)
    @Builder.Default
    private Integer currentOnline = 0;  // 当前在线人数

    @Column(nullable = false)
    @Builder.Default
    private Integer maxOnline = 1000;  // 最大在线人数

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private RoomStatus status = RoomStatus.WAITING;

    @Column(nullable = false)
    @Builder.Default
    private Boolean isPrivate = false;  // 是否私密房间

    @Column(length = 64)
    private String password;  // 私密房间密码（加密存储）

    @Column(nullable = false)
    @Builder.Default
    private Boolean allowGift = true;  // 是否允许送礼

    @Column(nullable = false)
    @Builder.Default
    private Boolean allowJoinMic = true;  // 是否允许申请上麦

    // ============================================================
    // 圈层字段（V5 迁移追加）
    // ============================================================

    /** 房间所属圈 ID（null 表示公开房间） */
    @Column(length = 64)
    private String circleId;

    /**
     * 圈层可见性级别：
     * CIRCLE_ONLY  = 仅圈内可见（第一级拦截）
     * CIRCLE_MASK  = 圈外可感知但内容遮罩（第二级拦截）
     * PUBLIC       = 所有人可见
     */
    @Column(nullable = false, length = 20)
    @Builder.Default
    private String visibilityLevel = "PUBLIC";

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

    public enum RoomStatus {
        WAITING,     // 等待开播
        LIVE,        // 直播中
        ENDED,       // 已结束
        BANNED       // 被封禁
    }
}
