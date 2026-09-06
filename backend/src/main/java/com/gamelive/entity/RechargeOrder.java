package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "recharge_orders")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RechargeOrder {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String orderId;  // 商户订单号

    @Column(unique = true, length = 64)
    private String tradeNo;  // 第三方交易流水号

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Column(nullable = false)
    private Long amount;  // 充值金额（分）

    @Column(nullable = false)
    private Long coins;  // 获得金币

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private PayChannel payChannel;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private OrderStatus status;

    @Column(length = 500)
    private String payUrl;  // 支付链接/二维码

    @Column(length = 500)
    private String notifyUrl;  // 异步通知地址

    @Column(length = 255)
    private String subject;  // 订单标题

    @Column(length = 500)
    private String description;  // 订单描述

    @Column(nullable = false)
    @Builder.Default
    private Integer expireMinutes = 30;  // 订单过期时间

    private LocalDateTime payTime;  // 支付时间

    private LocalDateTime expireTime;  // 过期时间

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    private LocalDateTime updateTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
        updateTime = LocalDateTime.now();
        if (expireTime == null) {
            expireTime = createTime.plusMinutes(expireMinutes);
        }
    }

    @PreUpdate
    protected void onUpdate() {
        updateTime = LocalDateTime.now();
    }

    public enum PayChannel {
        ALIPAY,       // 支付宝
        WECHAT_PAY,   // 微信支付
        APPLE_PAY     // Apple Pay
    }

    public enum OrderStatus {
        PENDING,      // 待支付
        PAID,         // 已支付
        EXPIRED,      // 已过期
        CANCELLED,    // 已取消
        REFUNDED      // 已退款
    }
}
