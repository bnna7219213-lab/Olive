package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 提现申请记录实体
 */
@Entity
@Table(name = "withdraw_requests",
       indexes = {
           @Index(name = "idx_withdraw_user", columnList = "user_id"),
           @Index(name = "idx_withdraw_status", columnList = "status"),
           @Index(name = "idx_withdraw_create_time", columnList = "create_time")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class WithdrawRequest {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /**
     * 申请单号
     */
    @Column(unique = true, nullable = false, length = 64)
    private String requestId;

    /**
     * 申请人（主播）
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    /**
     * 关联的主播账户
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "account_id", nullable = false)
    private AnchorAccount account;

    /**
     * 申请提现金额（金币）
     */
    @Column(nullable = false)
    private Long amount;

    /**
     * 折合人民币（元）
     */
    @Column(nullable = false)
    private Long amountCny;

    /**
     * 手续费（金币）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long fee = 0L;

    /**
     * 实际到账金额（金币，扣除手续费后）
     */
    @Column(nullable = false)
    private Long actualAmount;

    /**
     * 提现方式
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private WithdrawMethod method;

    /**
     * 收款账户信息（如支付宝账号、银行卡号等，JSON格式加密存储）
     */
    @Column(length = 500)
    private String accountInfo;

    /**
     * 收款人姓名
     */
    @Column(length = 64)
    private String accountName;

    /**
     * 审核状态
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private WithdrawStatus status = WithdrawStatus.PENDING;

    /**
     * 审核备注
     */
    @Column(length = 500)
    private String reviewRemark;

    /**
     * 审核人
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reviewer_id")
    private User reviewer;

    /**
     * 审核时间
     */
    private LocalDateTime reviewTime;

    /**
     * 打款时间
     */
    private LocalDateTime payoutTime;

    /**
     * 完成时间
     */
    private LocalDateTime completeTime;

    /**
     * 失败原因
     */
    @Column(length = 500)
    private String failReason;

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
     * 提现方式
     */
    public enum WithdrawMethod {
        ALIPAY,     // 支付宝
        WECHAT,     // 微信
        BANK_CARD   // 银行卡
    }

    /**
     * 提现状态
     */
    public enum WithdrawStatus {
        PENDING,       // 待审核
        APPROVED,      // 已通过，待打款
        REJECTED,      // 已拒绝
        PROCESSING,    // 打款中
        COMPLETED,     // 已完成
        FAILED,        // 打款失败
        CANCELLED      // 用户取消
    }
}
