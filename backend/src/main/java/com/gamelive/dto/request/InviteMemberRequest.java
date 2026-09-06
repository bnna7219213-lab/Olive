package com.gamelive.dto.request;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 邀请用户加入圈请求体
 */
@Data
public class InviteMemberRequest {

    @NotNull(message = "被邀请用户 ID 不能为空")
    private Long userId;

    /** 可选：指定角色 MEMBER / ADMIN */
    private String role = "MEMBER";
}
