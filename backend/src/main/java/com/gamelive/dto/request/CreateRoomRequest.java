package com.gamelive.dto.request;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class CreateRoomRequest {
    @NotBlank(message = "房间名称不能为空")
    private String name;
    
    private String description;
    
    private String coverImage;
    
    private Integer maxSeats = 8;
    
    private Boolean isPrivate = false;
    
    private String password;

    // 圈层字段
    private String circleId;           // 所属圈 ID（null 表示公开房间）
    private String visibilityLevel;    // 可见性级别：CIRCLE_ONLY / CIRCLE_MASK / PUBLIC
}
