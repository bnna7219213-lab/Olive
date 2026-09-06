package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "gift_records")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GiftRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "sender_id", nullable = false)
    private User sender;  // 送礼用户

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "receiver_id", nullable = false)
    private User receiver;  // 收礼用户

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id", nullable = false)
    private Room room;  // 所在房间

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "gift_id", nullable = false)
    private Gift gift;  // 礼物类型

    @Column(nullable = false)
    @Builder.Default
    private Integer quantity = 1;  // 数量

    @Column(nullable = false)
    private Long totalCoins;  // 总消耗金币

    @Column(nullable = false)
    @Builder.Default
    private Long totalDiamonds = 0L;  // 总钻石价值

    @Column(nullable = false)
    @Builder.Default
    private Long anchorRevenue = 0L;  // 主播收益

    @Column(length = 255)
    private String message;  // 祝福语

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private GiftRecordStatus status = GiftRecordStatus.SUCCESS;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum GiftRecordStatus {
        PENDING,    // 处理中
        SUCCESS,    // 成功
        FAILED,     // 失败
        REFUNDED    // 已退款
    }
}
