package com.gamelive.repository;

import com.gamelive.entity.GamePlayerStats;
import com.gamelive.entity.GameSession;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface GamePlayerStatsRepository extends JpaRepository<GamePlayerStats, Long> {

    List<GamePlayerStats> findBySession(GameSession session);

    @Query("SELECT gps FROM GamePlayerStats gps WHERE gps.user = :user ORDER BY gps.createTime DESC")
    Page<GamePlayerStats> findByUser(@Param("user") User user, Pageable pageable);

    @Query("SELECT gps FROM GamePlayerStats gps WHERE gps.session.sessionId = :sessionId ORDER BY gps.score DESC")
    List<GamePlayerStats> findBySessionIdOrderByScore(@Param("sessionId") String sessionId);

    @Query("SELECT gps FROM GamePlayerStats gps WHERE gps.user.id = :userId ORDER BY gps.createTime DESC")
    Page<GamePlayerStats> findByUserId(@Param("userId") Long userId, Pageable pageable);

    @Query("SELECT gps FROM GamePlayerStats gps WHERE gps.session.sessionId = :sessionId AND gps.user.id = :userId")
    Optional<GamePlayerStats> findBySessionIdAndUserId(@Param("sessionId") String sessionId, @Param("userId") Long userId);

    @Query("SELECT SUM(gps.kills) FROM GamePlayerStats gps WHERE gps.user.id = :userId")
    Long sumKillsByUserId(@Param("userId") Long userId);

    @Query("SELECT SUM(gps.score) FROM GamePlayerStats gps WHERE gps.user.id = :userId")
    Long sumScoreByUserId(@Param("userId") Long userId);

    @Query("SELECT COUNT(gps) FROM GamePlayerStats gps WHERE gps.user.id = :userId AND gps.result = 'WIN'")
    Long countWinsByUserId(@Param("userId") Long userId);

    @Query("SELECT gps FROM GamePlayerStats gps WHERE gps.user.id = :userId AND gps.session.audioFileUrl IS NOT NULL ORDER BY gps.createTime DESC")
    List<GamePlayerStats> findByUserIdWithRecording(@Param("userId") Long userId);
}
