package com.gamelive.dto.response;

import lombok.Builder;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 圈成员信息
 */
@Data
@Builder
public class CircleMemberResponse {
    private Long userId;
    private String username;
    private String nickname;
    private String avatar;
    private String memberRole;
    private Integer tier;          // 圈层等级
    private LocalDateTime joinTime;
}
