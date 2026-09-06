package com.gamelive.dto.request;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 设置成员圈层等级请求
 */
@Data
public class SetMemberTierRequest {
    /** 目标用户 ID */
    @NotNull
    private Long userId;

    /** 目标圈层等级（1~100） */
    @NotNull
    @Min(1)
    @Max(100)
    private Integer tier;
}
