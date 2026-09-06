package com.gamelive.dto.response;

import com.gamelive.entity.UserRestriction;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 用户限制记录响应DTO
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RestrictionResponse {

    private Long id;
    private Long userId;
    private String username;
    private String nickname;
    private String roomId;
    private String roomName;
    private Long gmId;
    private String restrictionType;
    private String reason;
    private LocalDateTime startTime;
    private LocalDateTime expireTime;
    private Boolean lifted;
    private LocalDateTime liftedTime;
    private Long remainingMinutes; // 剩余时长（分钟）

    public static RestrictionResponse fromEntity(UserRestriction restriction) {
        Long remaining = null;
        if (restriction.getExpireTime() != null && !restriction.getLifted()) {
            LocalDateTime now = LocalDateTime.now();
            if (restriction.getExpireTime().isAfter(now)) {
                remaining = java.time.Duration.between(now, restriction.getExpireTime()).toMinutes();
            }
        }

        return RestrictionResponse.builder()
                .id(restriction.getId())
                .userId(restriction.getUser().getId())
                .username(restriction.getUser().getUsername())
                .nickname(restriction.getUser().getNickname())
                .roomId(restriction.getRoom().getRoomId())
                .roomName(restriction.getRoom().getName())
                .gmId(restriction.getGm() != null ? restriction.getGm().getId() : null)
                .restrictionType(restriction.getRestrictionType().name())
                .reason(restriction.getReason())
                .startTime(restriction.getStartTime())
                .expireTime(restriction.getExpireTime())
                .lifted(restriction.getLifted())
                .liftedTime(restriction.getLiftedTime())
                .remainingMinutes(remaining)
                .build();
    }
}
