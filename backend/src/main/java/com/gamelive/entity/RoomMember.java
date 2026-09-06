package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 房间成员实体
 * 
 * 设计说明：
 * 1. 记录用户与房间的关联关系
 * 2. isInvisible 字段控制用户是否对其他普通用户可见
 * 3. 支持记录用户在房间内的状态（旁观/上麦等）
 * 
 * @author Olive Team
 * @since V1.0
 */
@Entity
@Table(name = "room_members",
       uniqueConstraints = @UniqueConstraint(columnNames = {"room_id", "user_id"}),
       indexes = {
           @Index(name = "idx_room_members_room", columnList = "room_id"),
           @Index(name = "idx_room_members_user", columnList = "user_id")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RoomMember {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /**
     * 关联的房间
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id", referencedColumnName = "roomId", nullable = false)
    private Room room;

    /**
     * 成员用户
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    /**
     * 成员类型
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private MemberType memberType = MemberType.NORMAL;

    /**
     * 是否对普通用户隐身
     * - true: 只有GM和管理员能看到此用户
     * - false: 对所有用户可见
     */
    @Column(nullable = false)
    @Builder.Default
    private Boolean isInvisible = false;

    /**
     * 进入房间时间
     */
    @Column(nullable = false)
    @Builder.Default
    private LocalDateTime joinTime = LocalDateTime.now();

    /**
     * 最后活跃时间
     */
    @Column(nullable = false)
    @Builder.Default
    private LocalDateTime lastActiveTime = LocalDateTime.now();

    /**
     * 累计在线时长（秒）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long totalOnlineSeconds = 0L;

    /**
     * 是否在线
     */
    @Column(nullable = false)
    @Builder.Default
    private Boolean isOnline = true;

    /**
     * 主动离开标记（用于区分踢出和主动离开）
     */
    @Column(nullable = false)
    @Builder.Default
    private Boolean leftByUser = false;

    /**
     * 加入来源
     */
    @Enumerated(EnumType.STRING)
    @Builder.Default
    private JoinSource joinSource = JoinSource.LIST;

    public enum MemberType {
        NORMAL,     // 普通成员
        ANCHOR,     // 主播（房主）
        VIP,        // VIP成员
        GM          // 隐形GM（实际上是系统标记，不通过UI显示）
    }

    public enum JoinSource {
        LIST,       // 从房间列表进入
        SHARE,      // 分享链接进入
        QR_CODE     // 二维码进入
    }

    @PrePersist
    protected void onCreate() {
        if (joinTime == null) joinTime = LocalDateTime.now();
        if (lastActiveTime == null) lastActiveTime = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        lastActiveTime = LocalDateTime.now();
    }
}
