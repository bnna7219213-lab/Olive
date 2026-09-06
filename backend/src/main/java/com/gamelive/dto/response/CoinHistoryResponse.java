package com.gamelive.dto.response;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 金币记录响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CoinHistoryResponse {

    private Long id;
    private Long amount;
    private String type; // EARN, SPEND, RECHARGE, WITHDRAW
    private String reason;
    private Long balanceBefore;
    private Long balanceAfter;
    private String relatedId; // 关联的订单/打赏等ID
    private LocalDateTime createdAt;

    public static CoinHistoryResponse of(Long id, Long amount, String type, String reason,
                                          Long balanceBefore, Long balanceAfter, String relatedId) {
        return CoinHistoryResponse.builder()
                .id(id)
                .amount(amount)
                .type(type)
                .reason(reason)
                .balanceBefore(balanceBefore)
                .balanceAfter(balanceAfter)
                .relatedId(relatedId)
                .createdAt(LocalDateTime.now())
                .build();
    }
}
