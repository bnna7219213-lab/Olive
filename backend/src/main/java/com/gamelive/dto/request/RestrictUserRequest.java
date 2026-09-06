package com.gamelive.dto.request;

import com.gamelive.entity.UserRestriction.RestrictionType;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;
import java.time.LocalDateTime;

/**
 * 用户限制请求DTO
 */
@Data
public class RestrictUserRequest {

    @NotNull(message = "被限制用户ID不能为空")
    private Long targetUserId;

    @NotNull(message = "限制类型不能为空")
    private RestrictionType restrictionType;

    @Size(max = 500, message = "限制原因不能超过500字符")
    private String reason;

    /**
     * 限制时长（分钟），null表示永久
     */
    private Long durationMinutes;

    /**
     * 计算过期时间
     */
    public LocalDateTime calculateExpireTime() {
        if (durationMinutes == null || durationMinutes <= 0) {
            return null; // 永久限制
        }
        return LocalDateTime.now().plusMinutes(durationMinutes);
    }
}
