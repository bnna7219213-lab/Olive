package com.gamelive.repository;

import com.gamelive.entity.GiftRecord;
import com.gamelive.entity.Room;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface GiftRecordRepository extends JpaRepository<GiftRecord, Long> {

    Page<GiftRecord> findByRoomOrderByCreateTimeDesc(Room room, Pageable pageable);

    Page<GiftRecord> findBySenderOrderByCreateTimeDesc(User sender, Pageable pageable);

    Page<GiftRecord> findByReceiverOrderByCreateTimeDesc(User receiver, Pageable pageable);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.room.roomId = :roomId ORDER BY gr.createTime DESC")
    Page<GiftRecord> findByRoomId(@Param("roomId") String roomId, Pageable pageable);

    @Query("SELECT SUM(gr.totalDiamonds) FROM GiftRecord gr WHERE gr.receiver.id = :userId AND gr.status = 'SUCCESS'")
    Long sumDiamondsByReceiver(@Param("userId") Long userId);

    @Query("SELECT SUM(gr.totalDiamonds) FROM GiftRecord gr WHERE gr.receiver.id = :userId AND gr.createTime >= :startTime AND gr.status = 'SUCCESS'")
    Long sumDiamondsByReceiverSince(@Param("userId") Long userId, @Param("startTime") LocalDateTime startTime);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.receiver.id = :userId ORDER BY gr.createTime DESC")
    List<GiftRecord> findTopGiftsByReceiver(@Param("userId") Long userId, Pageable pageable);
}
