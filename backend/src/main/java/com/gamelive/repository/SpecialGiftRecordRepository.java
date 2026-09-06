package com.gamelive.repository;

import com.gamelive.entity.SpecialGiftRecord;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

/**
 * 特殊礼物发放记录 Repository
 */
@Repository
public interface SpecialGiftRecordRepository extends JpaRepository<SpecialGiftRecord, Long> {

    /**
     * 根据记录编号查找
     */
    Optional<SpecialGiftRecord> findByRecordId(String recordId);

    /**
     * 根据接收者查询发放记录
     */
    Page<SpecialGiftRecord> findByReceiverOrderByCreateTimeDesc(User receiver, Pageable pageable);

    /**
     * 根据接收者ID查询发放记录
     */
    @Query("SELECT s FROM SpecialGiftRecord s WHERE s.receiver.id = :receiverId ORDER BY s.createTime DESC")
    Page<SpecialGiftRecord> findByReceiverId(@Param("receiverId") Long receiverId, Pageable pageable);

    /**
     * 根据操作人查询发放记录
     */
    Page<SpecialGiftRecord> findByOperatorOrderByCreateTimeDesc(User operator, Pageable pageable);

    /**
     * 根据发放类型查询记录
     */
    Page<SpecialGiftRecord> findByGiftTypeOrderByCreateTimeDesc(SpecialGiftRecord.GiftType giftType, Pageable pageable);

    /**
     * 根据状态查询记录
     */
    Page<SpecialGiftRecord> findByStatusOrderByCreateTimeDesc(SpecialGiftRecord.GiftStatus status, Pageable pageable);

    /**
     * 查询待生效的记录（定时发放）
     */
    @Query("SELECT s FROM SpecialGiftRecord s WHERE s.status = 'PENDING' AND s.effectiveTime <= :now")
    List<SpecialGiftRecord> findPendingToDeliver(@Param("now") LocalDateTime now);

    /**
     * 统计某用户收到的特殊礼物总额
     */
    @Query("SELECT COALESCE(SUM(s.totalCoins), 0) FROM SpecialGiftRecord s WHERE s.receiver.id = :userId AND s.status = 'DELIVERED'")
    Long sumDeliveredCoinsByReceiverId(@Param("userId") Long userId);

    /**
     * 统计某时间段内的特殊礼物总额
     */
    @Query("SELECT COALESCE(SUM(s.totalCoins), 0) FROM SpecialGiftRecord s WHERE s.createTime BETWEEN :start AND :end AND s.status = 'DELIVERED'")
    Long sumDeliveredCoinsBetween(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);

    /**
     * 按礼物类型统计发放总额
     */
    @Query("SELECT s.giftType, COALESCE(SUM(s.totalCoins), 0) FROM SpecialGiftRecord s WHERE s.status = 'DELIVERED' GROUP BY s.giftType")
    List<Object[]> sumByGiftType();

    /**
     * 获取TOP接收者
     */
    @Query("SELECT s.receiver.id, SUM(s.totalCoins) as total FROM SpecialGiftRecord s WHERE s.status = 'DELIVERED' GROUP BY s.receiver.id ORDER BY total DESC")
    List<Object[]> findTopReceivers(Pageable pageable);

    /**
     * 统计今日发放数量
     */
    @Query("SELECT COUNT(s) FROM SpecialGiftRecord s WHERE s.createTime >= :today AND s.status IN ('PENDING', 'DELIVERED')")
    long countTodayRecords(@Param("today") LocalDateTime today);
}
