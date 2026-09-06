package com.gamelive.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/**
 * 创建圈请求体
 */
@Data
public class CreateCircleRequest {

    @NotBlank(message = "圈名称不能为空")
    @Size(max = 128, message = "圈名称最长 128 字符")
    private String name;

    @Size(max = 500, message = "描述最长 500 字符")
    private String description;

    /**
     * PRIVATE / SEMI / PUBLIC
     */
    private String circleType = "PRIVATE";

    /**
     * INVITE_ONLY / APPLY / OPEN
     */
    private String inviteMode = "INVITE_ONLY";

    private Integer maxMembers = 500;

    private String avatar;

    private List<String> tags;
}
