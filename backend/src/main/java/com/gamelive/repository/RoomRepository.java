package com.gamelive.repository;

import com.gamelive.entity.Room;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface RoomRepository extends JpaRepository<Room, Long> {

    Optional<Room> findByRoomId(String roomId);

    @Query("SELECT r FROM Room r WHERE r.status = :status ORDER BY r.currentOnline DESC")
    Page<Room> findByStatus(@Param("status") Room.RoomStatus status, Pageable pageable);

    @Query("SELECT r FROM Room r WHERE r.status = 'LIVE' ORDER BY r.currentOnline DESC")
    List<Room> findLiveRooms();

    @Query("SELECT r FROM Room r WHERE r.anchor.id = :anchorId")
    List<Room> findByAnchorId(@Param("anchorId") Long anchorId);

    @Query("SELECT COUNT(r) FROM Room r WHERE r.status = 'LIVE'")
    long countLiveRooms();

    @Query("SELECT SUM(r.currentOnline) FROM Room r WHERE r.status = 'LIVE'")
    long sumLiveViewers();

    @Query("SELECT r FROM Room r WHERE r.status = 'LIVE' AND r.anchor.userId = :userId ORDER BY r.startedAt DESC LIMIT 1")
    Optional<Room> findActiveLiveRoomByUserId(@Param("userId") String userId);

    @Query("SELECT r FROM Room r WHERE r.circleId = :circleId AND r.status = :status ORDER BY r.updateTime DESC")
    List<Room> findByCircleIdAndStatus(@Param("circleId") String circleId, @Param("status") Room.RoomStatus status);
}
