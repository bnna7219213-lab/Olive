package com.gamelive.repository;

import com.gamelive.entity.RechargeOrder;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.Optional;

@Repository
public interface RechargeOrderRepository extends JpaRepository<RechargeOrder, Long> {

    Optional<RechargeOrder> findByOrderId(String orderId);

    Optional<RechargeOrder> findByTradeNo(String tradeNo);

    Page<RechargeOrder> findByUserOrderByCreateTimeDesc(User user, Pageable pageable);

    @Query("SELECT ro FROM RechargeOrder ro WHERE ro.user.id = :userId ORDER BY ro.createTime DESC")
    Page<RechargeOrder> findByUserId(@Param("userId") Long userId, Pageable pageable);

    @Modifying
    @Query("UPDATE RechargeOrder ro SET ro.status = 'EXPIRED' WHERE ro.status = 'PENDING' AND ro.expireTime < :now")
    int expireOrders(@Param("now") LocalDateTime now);

    @Query("SELECT SUM(ro.amount) FROM RechargeOrder ro WHERE ro.user.id = :userId AND ro.status = 'PAID' AND ro.createTime >= :startTime")
    Long sumPaidAmountSince(@Param("userId") Long userId, @Param("startTime") LocalDateTime startTime);

    @Query("SELECT COUNT(ro) FROM RechargeOrder ro WHERE ro.status = 'PAID' AND ro.createTime >= :startTime")
    Long countPaidOrdersSince(@Param("startTime") LocalDateTime startTime);
}
