package com.gamelive.service;

import com.gamelive.dto.request.GameStatsRequest;
import com.gamelive.dto.response.GameReplayResponse;
import com.gamelive.entity.*;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;

/**
 * 游戏场次服务
 * "史官"功能：记录游戏战报，与录音关联
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GameSessionService {

    private final GameSessionRepository gameSessionRepository;
    private final GamePlayerStatsRepository gamePlayerStatsRepository;
    private final UserRepository userRepository;
    private final RoomRepository roomRepository;
    private final WebSocketService webSocketService;
    private final RedisTemplate<String, Object> redisTemplate;

    /**
     * 创建游戏场次
     */
    @Transactional
    public GameSession createSession(String roomId, String gameType) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        String sessionId = "session_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);

        GameSession session = GameSession.builder()
                .sessionId(sessionId)
                .room(room)
                .gameType(GameSession.GameType.valueOf(gameType))
                .status(GameSession.SessionStatus.PENDING)
                .build();

        session = gameSessionRepository.save(session);

        // 存储到 Redis 供 DVR 回调时关联
        String sessionKey = "game:session:" + roomId;
        redisTemplate.opsForValue().set(sessionKey, sessionId, 2, TimeUnit.HOURS);

        log.info("Created game session: {} in room: {}", sessionId, roomId);
        return session;
    }

    /**
     * 开始游戏
     */
    @Transactional
    public GameSession startGame(String sessionId) {
        GameSession session = gameSessionRepository.findBySessionId(sessionId)
                .orElseThrow(() -> new RuntimeException("Session not found"));

        session.setStatus(GameSession.SessionStatus.PLAYING);
        session.setStartTime(LocalDateTime.now());
        session = gameSessionRepository.save(session);

        // 通知房间用户
        webSocketService.notifyGameStart(session.getRoom().getRoomId(), sessionId);

        log.info("Game started: {}", sessionId);
        return session;
    }

    /**
     * 结束游戏并保存战报
     */
    @Transactional
    public GameSession endGame(String sessionId, GameStatsRequest stats) {
        GameSession session = gameSessionRepository.findBySessionId(sessionId)
                .orElseThrow(() -> new RuntimeException("Session not found"));

        session.setStatus(GameSession.SessionStatus.FINISHED);
        session.setEndTime(LocalDateTime.now());
        
        // 计算游戏时长
        if (session.getStartTime() != null) {
            int duration = (int) java.time.Duration.between(session.getStartTime(), LocalDateTime.now()).getSeconds();
            session.setDuration(duration);
        }

        // 保存玩家统计
        if (stats != null && stats.getPlayers() != null) {
            for (GameStatsRequest.PlayerStats playerStats : stats.getPlayers()) {
                User user = userRepository.findById(playerStats.getUserId()).orElse(null);
                if (user != null) {
                    GamePlayerStats gps = GamePlayerStats.builder()
                            .session(session)
                            .user(user)
                            .kills(playerStats.getKills() != null ? playerStats.getKills() : 0)
                            .deaths(playerStats.getDeaths() != null ? playerStats.getDeaths() : 0)
                            .assists(playerStats.getAssists() != null ? playerStats.getAssists() : 0)
                            .score(playerStats.getScore() != null ? playerStats.getScore() : 0)
                            .damage(playerStats.getDamage() != null ? playerStats.getDamage() : 0)
                            .healing(playerStats.getHealing() != null ? playerStats.getHealing() : 0)
                            .playTime(playerStats.getPlayTime() != null ? playerStats.getPlayTime() : 0)
                            .result(GamePlayerStats.GameResult.valueOf(playerStats.getResult()))
                            .experienceEarned(calculateExp(playerStats))
                            .coinsEarned(calculateCoins(playerStats))
                            .build();

                    gamePlayerStatsRepository.save(gps);

                    // 发放奖励
                    userRepository.updateExperience(user.getId(), gps.getExperienceEarned(), calculateLevel(gps.getExperienceEarned()));
                    userRepository.updateCoins(user.getId(), gps.getCoinsEarned());

                    // 判断MVP
                    if (isMVP(gps, stats.getPlayers())) {
                        gps.setMvpReason("MVP - " + getMvpReason(gps));
                        gamePlayerStatsRepository.save(gps);
                    }
                }
            }
            session.setParticipantCount(stats.getPlayers().length);
        }

        session = gameSessionRepository.save(session);

        // 通知房间用户
        Map<String, Object> results = getSessionResults(session);
        webSocketService.notifyGameEnd(session.getRoom().getRoomId(), sessionId, results);

        // 清理 Redis
        String sessionKey = "game:session:" + session.getRoom().getRoomId();
        redisTemplate.delete(sessionKey);

        log.info("Game ended: {} with {} players", sessionId, session.getParticipantCount());
        return session;
    }

    /**
     * 更新录音文件URL
     */
    @Transactional
    public void updateRecordingUrl(String sessionId, String audioUrl) {
        GameSession session = gameSessionRepository.findBySessionId(sessionId).orElse(null);
        
        if (session != null) {
            session.setAudioFileUrl(audioUrl);
            session.setIsRecordingReady(true);
            session.setStatus(GameSession.SessionStatus.RECORDED);
            gameSessionRepository.save(session);
            
            // 关联 Redis 中的 DVR 信息
            String dvrKey = "dvr:" + session.getRoom().getRoomId();
            redisTemplate.opsForHash().put(dvrKey, "sessionId", sessionId);
            
            log.info("Updated recording URL for session {}: {}", sessionId, audioUrl);
        }
    }

    /**
     * 获取战报回放
     */
    @Transactional(readOnly = true)
    public GameReplayResponse getReplay(String sessionId) {
        GameSession session = gameSessionRepository.findBySessionId(sessionId)
                .orElseThrow(() -> new RuntimeException("Session not found"));

        List<GamePlayerStats> playerStats = gamePlayerStatsRepository
                .findBySessionIdOrderByScore(sessionId);

        List<GameReplayResponse.PlayerStatsResponse> playerResponses = playerStats.stream()
                .map(ps -> GameReplayResponse.PlayerStatsResponse.builder()
                        .user(com.gamelive.dto.response.UserProfile.fromEntity(ps.getUser()))
                        .kills(ps.getKills())
                        .deaths(ps.getDeaths())
                        .assists(ps.getAssists())
                        .score(ps.getScore())
                        .damage(ps.getDamage())
                        .healing(ps.getHealing())
                        .playTime(ps.getPlayTime())
                        .result(ps.getResult().name())
                        .mvpReason(ps.getMvpReason())
                        .build())
                .collect(Collectors.toList());

        // 确定胜利方
        String winnerTeam = determineWinner(playerStats);

        return GameReplayResponse.builder()
                .sessionId(sessionId)
                .gameType(session.getGameType().name())
                .duration(session.getDuration())
                .audioFileUrl(session.getAudioFileUrl())
                .startTime(session.getStartTime())
                .endTime(session.getEndTime())
                .playerStats(playerResponses)
                .winnerTeam(winnerTeam)
                .build();
    }

    /**
     * 获取用户历史战绩
     */
    @Transactional(readOnly = true)
    public Page<GamePlayerStats> getUserHistory(Long userId, int page, int size) {
        return gamePlayerStatsRepository.findByUserId(userId, PageRequest.of(page, size));
    }

    /**
     * 获取用户有录音的战绩
     */
    @Transactional(readOnly = true)
    public List<GamePlayerStats> getUserHistoryWithRecording(Long userId) {
        return gamePlayerStatsRepository.findByUserIdWithRecording(userId);
    }

    // ========== 私有辅助方法 ==========

    private int calculateExp(GameStatsRequest.PlayerStats stats) {
        int baseExp = 100;
        int killExp = (stats.getKills() != null ? stats.getKills() : 0) * 20;
        int assistExp = (stats.getAssists() != null ? stats.getAssists() : 0) * 10;
        int winBonus = "WIN".equals(stats.getResult()) ? 50 : 0;
        return baseExp + killExp + assistExp + winBonus;
    }

    private long calculateCoins(GameStatsRequest.PlayerStats stats) {
        long baseCoins = 50;
        long killCoins = (stats.getKills() != null ? stats.getKills() : 0) * 10;
        long winBonus = "WIN".equals(stats.getResult()) ? 100 : 0;
        return baseCoins + killCoins + winBonus;
    }

    private int calculateLevel(int totalExp) {
        // 每1000经验升一级
        return (totalExp / 1000) + 1;
    }

    private boolean isMVP(GamePlayerStats stats, GameStatsRequest.PlayerStats[] allPlayers) {
        // MVP判定：得分最高或击杀最多
        int maxScore = 0;
        int maxKills = 0;
        for (GameStatsRequest.PlayerStats ps : allPlayers) {
            if (ps.getScore() != null && ps.getScore() > maxScore) maxScore = ps.getScore();
            if (ps.getKills() != null && ps.getKills() > maxKills) maxKills = ps.getKills();
        }
        return stats.getScore() >= maxScore || stats.getKills() >= maxKills;
    }

    private String getMvpReason(GamePlayerStats stats) {
        if (stats.getKills() >= 10) return "Godlike!";
        if (stats.getKills() >= 5) return "Unstoppable!";
        if (stats.getScore() >= 1000) return "High Scorer!";
        if (stats.getAssists() >= 8) return "Team Player!";
        return "Excellent Performance!";
    }

    private String determineWinner(List<GamePlayerStats> stats) {
        long wins = stats.stream().filter(ps -> ps.getResult() == GamePlayerStats.GameResult.WIN).count();
        return wins > stats.size() / 2 ? "BLUE" : "RED";
    }

    private Map<String, Object> getSessionResults(GameSession session) {
        List<GamePlayerStats> stats = gamePlayerStatsRepository.findBySessionIdOrderByScore(session.getSessionId());
        return Map.of(
                "sessionId", session.getSessionId(),
                "gameType", session.getGameType().name(),
                "duration", session.getDuration(),
                "playerCount", stats.size(),
                "topPlayers", stats.stream().limit(3).map(ps -> Map.of(
                        "userId", ps.getUser().getId(),
                        "username", ps.getUser().getNickname() != null ? ps.getUser().getNickname() : ps.getUser().getUsername(),
                        "score", ps.getScore(),
                        "kills", ps.getKills()
                )).collect(Collectors.toList())
        );
    }
}
