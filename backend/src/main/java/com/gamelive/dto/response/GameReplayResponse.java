package com.gamelive.dto.response;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GameReplayResponse {
    private String sessionId;
    private String gameType;
    private Integer duration;
    private String audioFileUrl;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private List<PlayerStatsResponse> playerStats;
    private String winnerTeam;
    
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class PlayerStatsResponse {
        private UserProfile user;
        private Integer kills;
        private Integer deaths;
        private Integer assists;
        private Integer score;
        private Integer damage;
        private Integer healing;
        private Integer playTime;
        private String result;
        private String mvpReason;
    }
}
