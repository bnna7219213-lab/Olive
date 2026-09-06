package com.gamelive.dto.request;

import com.gamelive.entity.RoomGM.GMType;
import jakarta.validation.constraints.NotNull;
import lombok.Data;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 任命GM请求DTO
 */
@Data
public class AppointGMRequest {

    @NotNull(message = "目标用户ID不能为空")
    private Long targetUserId;

    /**
     * GM类型
     */
    private GMType gmType = GMType.APPOINTED;

    /**
     * 授予的权限列表
     */
    private List<String> permissions;

    /**
     * 生效时间（null表示立即生效）
     */
    private LocalDateTime effectiveTime;

    /**
     * 失效时间（null表示永久）
     */
    private LocalDateTime expireTime;
}
