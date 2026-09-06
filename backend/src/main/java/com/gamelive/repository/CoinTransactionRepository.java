package com.gamelive.repository;

import com.gamelive.entity.CoinTransaction;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;

@Repository
public interface CoinTransactionRepository extends JpaRepository<CoinTransaction, Long> {

    Page<CoinTransaction> findByUserOrderByCreateTimeDesc(User user, Pageable pageable);

    @Query("SELECT ct FROM CoinTransaction ct WHERE ct.user.id = :userId ORDER BY ct.createTime DESC")
    Page<CoinTransaction> findByUserId(@Param("userId") Long userId, Pageable pageable);

    @Query("SELECT ct FROM CoinTransaction ct WHERE ct.type = :type AND ct.user.id = :userId ORDER BY ct.createTime DESC")
    Page<CoinTransaction> findByUserIdAndType(@Param("userId") Long userId, @Param("type") CoinTransaction.TransactionType type, Pageable pageable);

    @Query("SELECT SUM(ct.amount) FROM CoinTransaction ct WHERE ct.user.id = :userId AND ct.createTime >= :startTime")
    Long sumAmountSince(@Param("userId") Long userId, @Param("startTime") LocalDateTime startTime);
}
