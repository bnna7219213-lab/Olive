package com.gamelive.repository;

import com.gamelive.entity.AnchorAccount;
import com.gamelive.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;

/**
 * 主播账户 Repository
 */
@Repository
public interface AnchorAccountRepository extends JpaRepository<AnchorAccount, Long> {

    /**
     * 根据用户查找账户
     */
    Optional<AnchorAccount> findByUser(User user);

    /**
     * 根据用户ID查找账户
     */
    Optional<AnchorAccount> findByUserId(Long userId);

    /**
     * 根据用户ID查找账户（加锁）
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT a FROM AnchorAccount a WHERE a.user.id = :userId")
    Optional<AnchorAccount> findByUserIdForUpdate(@Param("userId") Long userId);

    /**
     * 检查用户是否有账户
     */
    boolean existsByUserId(Long userId);

    /**
     * 根据状态查询账户
     */
    Page<AnchorAccount> findByStatus(AnchorAccount.AccountStatus status, Pageable pageable);

    /**
     * 查询所有主播账户（分页）
     */
    @Query("SELECT a FROM AnchorAccount a JOIN FETCH a.user WHERE a.status = :status")
    Page<AnchorAccount> findAllByStatusWithUser(@Param("status") AnchorAccount.AccountStatus status, Pageable pageable);

    /**
     * 按累计收益排序（获取TOP主播）
     */
    List<AnchorAccount> findTop10ByStatusOrderByTotalRevenueDesc(AnchorAccount.AccountStatus status);

    /**
     * 按余额排序（获取高余额账户）
     */
    List<AnchorAccount> findTop10ByStatusOrderByBalanceDesc(AnchorAccount.AccountStatus status);

    /**
     * 统计总收入
     */
    @Query("SELECT COALESCE(SUM(a.totalRevenue), 0) FROM AnchorAccount a WHERE a.status = 'ACTIVE'")
    Long sumTotalRevenue();

    /**
     * 统计总余额
     */
    @Query("SELECT COALESCE(SUM(a.balance), 0) FROM AnchorAccount a WHERE a.status = 'ACTIVE'")
    Long sumTotalBalance();

    /**
     * 统计总提现金额
     */
    @Query("SELECT COALESCE(SUM(a.withdrawnAmount), 0) FROM AnchorAccount a WHERE a.status = 'ACTIVE'")
    Long sumWithdrawnAmount();
}
