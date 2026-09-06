package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "coin_transactions")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CoinTransaction {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String transactionId;  // 交易流水号

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private TransactionType type;

    @Column(nullable = false)
    private Long amount;  // 变动金额（正负）

    @Column(nullable = false)
    private Long balanceBefore;  // 变动前余额

    @Column(nullable = false)
    private Long balanceAfter;  // 变动后余额

    @Column(length = 255)
    private String description;  // 描述

    @Column(length = 64)
    private String referenceId;  // 关联ID（如礼物记录ID）

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private TransactionStatus status = TransactionStatus.COMPLETED;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum TransactionType {
        RECHARGE,        // 充值
        GIFT_SENT,       // 送礼
        GIFT_RECEIVED,   // 收礼分成
        DAILY_BONUS,     // 每日奖励
        GAME_REWARD,     // 游戏奖励
        SYSTEM_BONUS,   // 系统奖励
        WITHDRAW,        // 提现
        PENALTY          // 惩罚
    }

    public enum TransactionStatus {
        PENDING,
        COMPLETED,
        FAILED,
        CANCELLED
    }
}
