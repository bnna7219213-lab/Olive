package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 主播资金账户实体
 * 
 * 功能说明：
 * 1. 每个主播拥有独立的资金账户（类似资金池）
 * 2. 接收用户礼物打赏分成
 * 3. 接收平台特殊礼物奖励
 * 4. 支持提现申请和审核
 * 5. 完整的资金流水记录
 * 
 * @author GameLive Team
 * @since V1.0
 */
@Entity
@Table(name = "anchor_accounts",
       indexes = {
           @Index(name = "idx_anchor_accounts_user", columnList = "user_id", unique = true),
           @Index(name = "idx_anchor_accounts_status", columnList = "status")
       })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AnchorAccount {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /**
     * 关联的用户（主播）
     */
    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false, unique = true)
    private User user;

    /**
     * 账户余额（金币，可提现）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long balance = 0L;

    /**
     * 累计总收入（金币）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long totalRevenue = 0L;

    /**
     * 已提现总额（金币）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long withdrawnAmount = 0L;

    /**
     * 待处理提现金额（金币，审核中）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long pendingWithdrawAmount = 0L;

    /**
     * 平台累计奖励（特殊礼物等）
     */
    @Column(nullable = false)
    @Builder.Default
    private Long platformBonus = 0L;

    /**
     * 账户状态
     */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private AccountStatus status = AccountStatus.ACTIVE;

    /**
     * 账户备注（如结算周期、签约等级等）
     */
    @Column(length = 500)
    private String remark;

    /**
     * 最后提现时间
     */
    private LocalDateTime lastWithdrawTime;

    /**
     * 最后变动时间
     */
    @Column(nullable = false)
    private LocalDateTime lastChangeTime;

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
        lastChangeTime = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        updateTime = LocalDateTime.now();
    }

    /**
     * 账户状态枚举
     */
    public enum AccountStatus {
        ACTIVE,      // 正常
        FROZEN,      // 冻结
        CLOSED       // 已关闭
    }

    // ==================== 业务方法 ====================

    /**
     * 增加收入
     */
    public void addRevenue(Long amount) {
        this.balance += amount;
        this.totalRevenue += amount;
        this.lastChangeTime = LocalDateTime.now();
    }

    /**
     * 减少余额（提现申请时）
     */
    public void subtractBalance(Long amount) {
        this.balance -= amount;
        this.pendingWithdrawAmount += amount;
        this.lastChangeTime = LocalDateTime.now();
    }

    /**
     * 确认提现成功
     */
    public void confirmWithdraw(Long amount) {
        this.pendingWithdrawAmount -= amount;
        this.withdrawnAmount += amount;
        this.lastWithdrawTime = LocalDateTime.now();
        this.lastChangeTime = LocalDateTime.now();
    }

    /**
     * 取消提现（拒绝或撤回）
     */
    public void cancelWithdraw(Long amount) {
        this.pendingWithdrawAmount -= amount;
        this.balance += amount;
        this.lastChangeTime = LocalDateTime.now();
    }

    /**
     * 增加平台奖励
     */
    public void addPlatformBonus(Long amount) {
        this.balance += amount;
        this.platformBonus += amount;
        this.totalRevenue += amount;
        this.lastChangeTime = LocalDateTime.now();
    }

    /**
     * 获取可提现余额
     */
    public Long getAvailableBalance() {
        return this.balance - this.pendingWithdrawAmount;
    }

    /**
     * 检查是否可以提现
     */
    public boolean canWithdraw(Long amount) {
        return this.status == AccountStatus.ACTIVE 
            && this.balance >= amount
            && this.pendingWithdrawAmount == 0L;
    }
}
