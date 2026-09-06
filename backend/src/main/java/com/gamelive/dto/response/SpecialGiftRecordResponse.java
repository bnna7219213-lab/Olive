package com.gamelive.dto.response;

import com.gamelive.entity.SpecialGiftRecord;
import com.gamelive.entity.User;
import lombok.Builder;
import lombok.Data;
import java.time.LocalDateTime;

/**
 * 特殊礼物发放记录响应 DTO
 */
@Data
@Builder
public class SpecialGiftRecordResponse {

    private Long id;
    private String recordId;

    // 礼物信息
    private String giftType;
    private String giftName;
    private Integer quantity;
    private Long coinValue;
    private Long totalCoins;
    private Long cnyValue;
    private String reason;
    private String activityId;
    private String activityName;
    private String status;

    // 接收者信息
    private Long receiverId;
    private String receiverNickname;
    private String receiverAvatar;

    // 房间信息
    private Long roomId;
    private String roomName;

    // 操作人信息
    private Long operatorId;
    private String operatorNickname;

    // 时间信息
    private LocalDateTime effectiveTime;
    private LocalDateTime deliverTime;
    private LocalDateTime createTime;

    // 撤销信息
    private String cancelReason;
    private Long cancelledById;
    private String cancelledByNickname;
    private LocalDateTime cancelledTime;

    /**
     * 从实体转换
     */
    public static SpecialGiftRecordResponse fromEntity(SpecialGiftRecord record) {
        if (record == null) return null;

        User receiver = record.getReceiver();
        User operator = record.getOperator();
        User cancelledBy = record.getCancelledBy();

        return SpecialGiftRecordResponse.builder()
                .id(record.getId())
                .recordId(record.getRecordId())
                .giftType(record.getGiftType().name())
                .giftName(record.getGiftName())
                .quantity(record.getQuantity())
                .coinValue(record.getCoinValue())
                .totalCoins(record.getTotalCoins())
                .cnyValue(record.getCnyValue())
                .reason(record.getReason())
                .activityId(record.getActivityId())
                .activityName(record.getActivityName())
                .status(record.getStatus().name())
                .receiverId(receiver != null ? receiver.getId() : null)
                .receiverNickname(receiver != null ? receiver.getNickname() : null)
                .receiverAvatar(receiver != null ? receiver.getAvatar() : null)
                .roomId(record.getRoom() != null ? record.getRoom().getId() : null)
                .roomName(record.getRoom() != null ? record.getRoom().getName() : null)
                .operatorId(operator != null ? operator.getId() : null)
                .operatorNickname(operator != null ? operator.getNickname() : null)
                .effectiveTime(record.getEffectiveTime())
                .deliverTime(record.getDeliverTime())
                .createTime(record.getCreateTime())
                .cancelReason(record.getCancelReason())
                .cancelledById(cancelledBy != null ? cancelledBy.getId() : null)
                .cancelledByNickname(cancelledBy != null ? cancelledBy.getNickname() : null)
                .cancelledTime(record.getCancelledTime())
                .build();
    }
}
