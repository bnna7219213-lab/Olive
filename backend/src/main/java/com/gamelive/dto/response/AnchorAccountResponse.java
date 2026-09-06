package com.gamelive.dto.response;

import com.gamelive.entity.AnchorAccount;
import com.gamelive.entity.User;
import lombok.Builder;
import lombok.Data;
import java.time.LocalDateTime;

/**
 * 主播账户响应 DTO
 */
@Data
@Builder
public class AnchorAccountResponse {

    private Long id;
    private Long userId;
    private String username;
    private String nickname;
    private String avatar;
    private String role;

    // 账户信息
    private Long balance;                    // 账户余额
    private Long totalRevenue;                // 累计总收入
    private Long withdrawnAmount;             // 已提现
    private Long pendingWithdrawAmount;        // 待处理提现
    private Long platformBonus;               // 平台奖励
    private Long availableBalance;            // 可提现余额
    private String status;                    // 账户状态

    // 时间信息
    private LocalDateTime lastWithdrawTime;
    private LocalDateTime lastChangeTime;
    private LocalDateTime createTime;

    /**
     * 从实体转换
     */
    public static AnchorAccountResponse fromEntity(AnchorAccount account) {
        if (account == null) return null;

        User user = account.getUser();
        return AnchorAccountResponse.builder()
                .id(account.getId())
                .userId(user != null ? user.getId() : null)
                .username(user != null ? user.getUsername() : null)
                .nickname(user != null ? user.getNickname() : null)
                .avatar(user != null ? user.getAvatar() : null)
                .role(user != null ? user.getRole().name() : null)
                .balance(account.getBalance())
                .totalRevenue(account.getTotalRevenue())
                .withdrawnAmount(account.getWithdrawnAmount())
                .pendingWithdrawAmount(account.getPendingWithdrawAmount())
                .platformBonus(account.getPlatformBonus())
                .availableBalance(account.getAvailableBalance())
                .status(account.getStatus().name())
                .lastWithdrawTime(account.getLastWithdrawTime())
                .lastChangeTime(account.getLastChangeTime())
                .createTime(account.getCreateTime())
                .build();
    }
}
