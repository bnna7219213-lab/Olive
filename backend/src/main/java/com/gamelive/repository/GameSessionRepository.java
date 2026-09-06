package com.gamelive.repository;

import com.gamelive.entity.GameSession;
import com.gamelive.entity.Room;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@Repository
public interface GameSessionRepository extends JpaRepository<GameSession, Long> {

    Optional<GameSession> findBySessionId(String sessionId);

    List<GameSession> findByRoom(Room room);

    @Query("SELECT gs FROM GameSession gs WHERE gs.room.roomId = :roomId ORDER BY gs.startTime DESC")
    Page<GameSession> findByRoomId(@Param("roomId") String roomId, Pageable pageable);

    @Query("SELECT gs FROM GameSession gs WHERE gs.status = 'FINISHED' ORDER BY gs.endTime DESC")
    Page<GameSession> findRecentFinishedSessions(Pageable pageable);

    @Modifying
    @Query("UPDATE GameSession gs SET gs.audioFileUrl = :audioUrl, gs.isRecordingReady = true, gs.status = 'RECORDED' WHERE gs.sessionId = :sessionId")
    int updateAudioFile(@Param("sessionId") String sessionId, @Param("audioUrl") String audioUrl);

    @Query("SELECT gs FROM GameSession gs WHERE gs.isRecordingReady = true ORDER BY gs.endTime DESC")
    List<GameSession> findRecordedSessions();

    @Query("SELECT COUNT(gs) FROM GameSession gs WHERE gs.room.anchor.id = :anchorId AND gs.status = 'RECORDED'")
    long countRecordedSessionsByAnchor(@Param("anchorId") Long anchorId);
}
