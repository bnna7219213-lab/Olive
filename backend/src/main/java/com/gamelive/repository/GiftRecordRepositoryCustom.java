package com.gamelive.repository;

import com.gamelive.entity.GiftRecord;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 礼物记录仓库 - 包含统计查询方法
 */
@Repository
public interface GiftRecordRepositoryCustom extends JpaRepository<GiftRecord, Long> {

    Page<GiftRecord> findByRoomOrderByCreateTimeDesc(com.gamelive.entity.Room room, Pageable pageable);

    Page<GiftRecord> findBySenderOrderByCreateTimeDesc(com.gamelive.entity.User sender, Pageable pageable);

    Page<GiftRecord> findByReceiverOrderByCreateTimeDesc(com.gamelive.entity.User receiver, Pageable pageable);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.room.roomId = :roomId ORDER BY gr.createTime DESC")
    Page<GiftRecord> findByRoomId(@Param("roomId") String roomId, Pageable pageable);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.receiver.id = :userId AND gr.status = 'SUCCESS'")
    Long sumDiamondsByReceiver(@Param("userId") Long userId);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.receiver.id = :userId AND gr.createTime >= :startTime AND gr.status = 'SUCCESS'")
    Long sumDiamondsByReceiverSince(@Param("userId") Long userId, @Param("startTime") LocalDateTime startTime);

    @Query("SELECT gr FROM GiftRecord gr WHERE gr.receiver.id = :userId ORDER BY gr.createTime DESC")
    List<GiftRecord> findTopGiftsByReceiver(@Param("userId") Long userId, Pageable pageable);

    /**
     * 按时间范围查询礼物记录
     */
    List<GiftRecord> findByCreateTimeBetween(LocalDateTime start, LocalDateTime end);

    /**
     * 统计某房间某时间范围内的礼物数量
     */
    @Query("SELECT COUNT(gr) FROM GiftRecord gr WHERE gr.room.roomId = :roomId AND gr.createTime >= :startTime")
    Long countByRoomIdSince(@Param("roomId") String roomId, @Param("startTime") LocalDateTime startTime);

    /**
     * 统计某房间某时间范围内的礼物钻石总值
     */
    @Query("SELECT COALESCE(SUM(gr.totalDiamonds), 0) FROM GiftRecord gr WHERE gr.room.roomId = :roomId AND gr.createTime >= :startTime")
    Long sumDiamondsByRoomIdSince(@Param("roomId") String roomId, @Param("startTime") LocalDateTime startTime);
}
