package com.gamelive.controller;

import com.gamelive.dto.request.GameStatsRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.GameReplayResponse;
import com.gamelive.entity.GamePlayerStats;
import com.gamelive.entity.GameSession;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.GameSessionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 游戏控制器
 */
@RestController
@RequestMapping("/api/games")
@RequiredArgsConstructor
@Slf4j
public class GameController {

    private final GameSessionService gameSessionService;
    private final CustomUserDetailsService userDetailsService;

    /**
     * 创建游戏场次
     */
    @PostMapping("/sessions")
    public ResponseEntity<ApiResponse<GameSession>> createSession(
            Authentication authentication,
            @RequestBody Map<String, String> request) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        String roomId = request.get("roomId");
        String gameType = request.get("gameType");
        
        GameSession session = gameSessionService.createSession(roomId, gameType);
        return ResponseEntity.ok(ApiResponse.success(session));
    }

    /**
     * 开始游戏
     */
    @PostMapping("/sessions/{sessionId}/start")
    public ResponseEntity<ApiResponse<GameSession>> startGame(@PathVariable String sessionId) {
        GameSession session = gameSessionService.startGame(sessionId);
        return ResponseEntity.ok(ApiResponse.success(session));
    }

    /**
     * 结束游戏
     */
    @PostMapping("/sessions/{sessionId}/end")
    public ResponseEntity<ApiResponse<GameSession>> endGame(
            @PathVariable String sessionId,
            @RequestBody(required = false) GameStatsRequest stats) {
        
        GameSession session = gameSessionService.endGame(sessionId, stats);
        return ResponseEntity.ok(ApiResponse.success(session));
    }

    /**
     * 获取战报回放
     */
    @GetMapping("/sessions/{sessionId}/replay")
    public ResponseEntity<ApiResponse<GameReplayResponse>> getReplay(@PathVariable String sessionId) {
        GameReplayResponse replay = gameSessionService.getReplay(sessionId);
        return ResponseEntity.ok(ApiResponse.success(replay));
    }

    /**
     * 获取用户历史战绩
     */
    @GetMapping("/history")
    public ResponseEntity<ApiResponse<Page<GamePlayerStats>>> getUserHistory(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        Page<GamePlayerStats> history = gameSessionService.getUserHistory(user.getId(), page, size);
        return ResponseEntity.ok(ApiResponse.success(history));
    }

    /**
     * 获取用户有录音的战绩
     */
    @GetMapping("/history/recorded")
    public ResponseEntity<ApiResponse<java.util.List<GamePlayerStats>>> getUserRecordedHistory(
            Authentication authentication) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        java.util.List<GamePlayerStats> history = gameSessionService.getUserHistoryWithRecording(user.getId());
        return ResponseEntity.ok(ApiResponse.success(history));
    }
}
