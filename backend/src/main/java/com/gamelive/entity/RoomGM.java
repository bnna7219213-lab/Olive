package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 房间GM（隐形管理员）实体
 * 
 * 设计说明：
 * 1. GM用户对普通用户完全隐身（通过RoomMember.isInvisible字段控制）
 * 2. GM之间可以互相看到对方
 * 3. 每个房间可以有多个GM
 * 4. GM可以是平台管理员或房主任命的用户
 * 
 * @author Olive Team
 * @since V1.0
 */
@Entity
@Table(name = "room_gms", 
       uniqueConstraints = @UniqueConstraint(columnNames = {"room_id", "user_id"}),
       indexes = {
           @Index(name = "idx_room_gms_room", columnList = "room_id"),
           @Index(name = "idx_room_gms_user", columnList = "user_id")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RoomGM {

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
     * GM用户
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    /**
     * GM类型
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private GMType gmType = GMType.SYSTEM;

    /**
     * GM权限列表（JSON格式存储）
     * 如：["KICK", "MUTE", "BAN_GIFT", "BAN_MIC", "MANAGE_GM"]
     */
    @Column(length = 500)
    private String permissions;

    /**
     * 任命者（谁任命了这个GM）
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointed_by")
    private User appointedBy;

    /**
     * 生效时间（可以为未来时间，支持预约GM）
     */
    @Column(nullable = false)
    @Builder.Default
    private LocalDateTime effectiveTime = LocalDateTime.now();

    /**
     * 失效时间（可以为null，表示永久生效）
     */
    private LocalDateTime expireTime;

    /**
     * 是否启用
     */
    @Column(nullable = false)
    @Builder.Default
    private Boolean enabled = true;

    /**
     * 创建时间
     */
    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum GMType {
        SYSTEM,    // 系统GM（每个房间自动创建，不可删除）
        ADMIN,     // 平台管理员指派的GM
        ANCHOR,    // 房主兼任GM
        APPOINTED  // 房主任命的GM
    }
}
