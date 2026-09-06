package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 用户在房间内的限制/处罚记录
 * 
 * 支持的限制类型：
 * - 禁言 (MUTE)
 * - 禁止发礼物 (BAN_GIFT)
 * - 禁止上麦 (BAN_MIC)
 * - 踢出房间 (KICK)
 * - 禁止进入 (BAN_ENTER)
 * 
 * @author Olive Team
 * @since V1.0
 */
@Entity
@Table(name = "user_restrictions",
       indexes = {
           @Index(name = "idx_restrictions_user", columnList = "user_id"),
           @Index(name = "idx_restrictions_room", columnList = "room_id"),
           @Index(name = "idx_restrictions_expire", columnList = "expire_time")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UserRestriction {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /**
     * 被限制的用户
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    /**
     * 关联的房间
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id", referencedColumnName = "roomId", nullable = false)
    private Room room;

    /**
     * 执行限制的GM
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "gm_id")
    private RoomGM gm;

    /**
     * 限制类型
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private RestrictionType restrictionType;

    /**
     * 限制原因
     */
    @Column(length = 500)
    private String reason;

    /**
     * 限制生效时间
     */
    @Column(nullable = false)
    @Builder.Default
    private LocalDateTime startTime = LocalDateTime.now();

    /**
     * 限制到期时间（null表示永久）
     */
    private LocalDateTime expireTime;

    /**
     * 是否已解除
     */
    @Column(nullable = false)
    @Builder.Default
    private Boolean lifted = false;

    /**
     * 解除者
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "lifted_by")
    private User liftedBy;

    /**
     * 解除时间
     */
    private LocalDateTime liftedTime;

    /**
     * 创建时间
     */
    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    /**
     * 检查限制是否仍然有效
     */
    public boolean isActive() {
        if (lifted) return false;
        if (expireTime != null && expireTime.isBefore(LocalDateTime.now())) return false;
        return true;
    }

    public enum RestrictionType {
        MUTE,           // 禁言（禁止发送聊天消息）
        BAN_GIFT,       // 禁止送礼
        BAN_MIC,       // 禁止上麦
        KICK,           // 踢出（临时踢出，可设置禁止再进入时长）
        BAN_ENTER,      // 禁止进入
        REDUCE_PRIORITY // 降权（限制某些特权功能）
    }
}
