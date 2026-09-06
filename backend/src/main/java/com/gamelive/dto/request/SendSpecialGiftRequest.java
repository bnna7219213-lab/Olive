package com.gamelive.dto.request;

import com.gamelive.entity.SpecialGiftRecord;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;
import java.time.LocalDateTime;

/**
 * 发放特殊礼物请求
 */
@Data
public class SendSpecialGiftRequest {

    /**
     * 接收者用户ID
     */
    @NotNull(message = "接收者ID不能为空")
    private Long receiverId;

    /**
     * 关联房间ID（可选）
     */
    private Long roomId;

    /**
     * 礼物类型
     */
    @NotNull(message = "礼物类型不能为空")
    private SpecialGiftRecord.GiftType giftType;

    /**
     * 礼物名称
     */
    @NotBlank(message = "礼物名称不能为空")
    private String giftName;

    /**
     * 礼物数量
     */
    @Min(value = 1, message = "数量至少为1")
    private Integer quantity = 1;

    /**
     * 单个礼物金币价值
     */
    @NotNull(message = "金币价值不能为空")
    @Min(value = 1, message = "金币价值至少为1")
    private Long coinValue;

    /**
     * 发放原因/备注
     */
    @NotBlank(message = "发放原因不能为空")
    private String reason;

    /**
     * 关联活动ID（可选）
     */
    private String activityId;

    /**
     * 关联活动名称（可选）
     */
    private String activityName;

    /**
     * 定时发放时间（可选，null表示立即发放）
     */
    private LocalDateTime scheduledTime;
}
