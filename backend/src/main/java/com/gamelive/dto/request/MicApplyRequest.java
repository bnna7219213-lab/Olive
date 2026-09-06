package com.gamelive.dto.request;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

@Data
public class MicApplyRequest {
    @NotNull(message = "房间ID不能为空")
    private String roomId;
    
    @Min(value = 0, message = "麦位序号不能小于0")
    private Integer seatIndex;  // 可选，指定申请某个麦位
}
