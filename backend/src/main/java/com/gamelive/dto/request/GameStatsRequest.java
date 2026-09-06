package com.gamelive.dto.request;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class GameStatsRequest {
    @NotBlank(message = "场次ID不能为空")
    private String sessionId;
    
    @NotBlank(message = "游戏类型不能为空")
    private String gameType;
    
    private PlayerStats[] players;
    
    @Data
    public static class PlayerStats {
        private Long userId;
        private Integer kills;
        private Integer deaths;
        private Integer assists;
        private Integer score;
        private Integer damage;
        private Integer healing;
        private Integer playTime;
        private String result;
    }
}
