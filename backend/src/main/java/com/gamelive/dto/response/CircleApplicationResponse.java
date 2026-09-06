package com.gamelive.dto.response;

import lombok.Builder;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 圈加入申请信息
 */
@Data
@Builder
public class CircleApplicationResponse {
    private String applicationId;
    private String circleId;
    private String circleName;
    private Long applicantId;
    private String applicantNickname;
    private String applicantAvatar;
    private String message;
    private String status;
    private LocalDateTime createTime;
}
