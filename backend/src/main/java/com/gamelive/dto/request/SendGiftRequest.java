package com.gamelive.dto.request;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

@Data
public class SendGiftRequest {
    @NotBlank(message = "礼物ID不能为空")
    private String giftId;
    
    @NotBlank(message = "房间ID不能为空")
    private String roomId;
    
    @NotNull(message = "数量不能为空")
    @Min(value = 1, message = "数量必须大于0")
    private Integer quantity;
    
    private String message;  // 祝福语
}
