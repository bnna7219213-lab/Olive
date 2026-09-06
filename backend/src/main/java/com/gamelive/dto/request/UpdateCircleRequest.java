package com.gamelive.dto.request;

import lombok.Data;

import java.util.List;

/**
 * 更新圈设置请求体
 */
@Data
public class UpdateCircleRequest {

    private String name;
    private String description;
    private String circleType;
    private String inviteMode;
    private Integer maxMembers;
    private String avatar;
    private List<String> tags;
    /** 圈当前信息保密层级（仅在圈层V8启用时使用） */
    private Integer currentInfoTier;
}
