package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 特殊礼物发放记录实体
 * 
 * 功能说明：
 * 1. 记录后台发放的所有特殊礼物
 * 2. 这些礼物由充值支付产生
 * 3. 仅后台管理系统可操作
 * 4. 资金汇入主播账户
 * 
 * @author GameLive Team
 * @since V1.0
 */
@Entity
@Table(name = "special_gift_records",
       indexes = {
           @Index(name = "idx_special_gift_record_id", columnList = "record_id"),
           @Index(name = "idx_special_gift_receiver", columnList = "receiver_id"),
           @Index(name = "idx_special_gift_type", columnList = "gift_type"),
           @Index(name = "idx_special_gift_operator", columnList = "operator_id"),
           @Index(name = "idx_special_gift_create_time", columnList = "create_time")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SpecialGiftRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /**
     * 发放记录编号
     */
    @Column(unique = true, nullable = false, length = 64)
    private String recordId;

    /**
     * 发放类型
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private GiftType giftType;

    /**
     * 礼物名称（如：平台奖励、活动补贴、签约奖金等）
     */
    @Column(nullable = false, length = 128)
    private String giftName;

    /**
     * 接收者（主播/用户）
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "receiver_id", nullable = false)
    private User receiver;

    /**
     * 关联的房间（可选）
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id")
    private Room room;

    /**
     * 礼物数量
     */
    @Column(nullable = false)
    @Builder.Default
    private Integer quantity = 1;

    /**
     * 单个礼物金币价值
     */
    @Column(nullable = false)
    private Long coinValue;

    /**
     * 总金币价值
     */
    @Column(nullable = false)
    private Long totalCoins;

    /**
     * 折合人民币（元）
     */
    @Column(nullable = false)
    private Long cnyValue;

    /**
     * 发放原因/备注
     */
    @Column(length = 500)
    private String reason;

    /**
     * 关联的活动ID（可选）
     */
    @Column(length = 64)
    private String activityId;

    /**
     * 关联的活动名称（可选）
     */
    @Column(length = 128)
    private String activityName;

    /**
     * 发放状态
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private GiftStatus status = GiftStatus.PENDING;

    /**
     * 操作人（管理员）
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "operator_id", nullable = false)
    private User operator;

    /**
     * 生效时间（定时发放时使用）
     */
    private LocalDateTime effectiveTime;

    /**
     * 发放时间
     */
    private LocalDateTime deliverTime;

    /**
     * 撤销原因
     */
    @Column(length = 500)
    private String cancelReason;

    /**
     * 撤销操作人
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "cancelled_by")
    private User cancelledBy;

    /**
     * 撤销时间
     */
    private LocalDateTime cancelledTime;

    /**
     * 创建时间
     */
    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    /**
     * 更新时间
     */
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

    /**
     * 特殊礼物类型
     */
    public enum GiftType {
        PLATFORM_BONUS,    // 平台奖励
        ACTIVITY_REWARD,  // 活动奖励
        SIGNING_BONUS,     // 签约奖金
        PROMOTION,        // 推广奖励
        ANNIVERSARY,      // 周年纪念
        FESTIVAL,         // 节日福利
        SPECIAL,          // 特殊奖励
        COMPENSATION      // 补偿
    }

    /**
     * 发放状态
     */
    public enum GiftStatus {
        PENDING,      // 待生效
        DELIVERED,    // 已发放
        EXPIRED,      // 已过期
        CANCELLED     // 已撤销
    }
}
