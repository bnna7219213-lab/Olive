package com.gamelive.repository;

import com.gamelive.entity.WithdrawRequest;
import com.gamelive.entity.AnchorAccount;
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
 * 提现申请 Repository
 */
@Repository
public interface WithdrawRequestRepository extends JpaRepository<WithdrawRequest, Long> {

    /**
     * 根据申请编号查找
     */
    Optional<WithdrawRequest> findByRequestId(String requestId);

    /**
     * 根据用户查询申请记录
     */
    Page<WithdrawRequest> findByUserIdOrderByCreateTimeDesc(Long userId, Pageable pageable);

    /**
     * 根据账户查询申请记录
     */
    Page<WithdrawRequest> findByAccountOrderByCreateTimeDesc(AnchorAccount account, Pageable pageable);

    /**
     * 根据状态查询申请记录
     */
    Page<WithdrawRequest> findByStatusOrderByCreateTimeDesc(WithdrawRequest.WithdrawStatus status, Pageable pageable);

    /**
     * 根据状态查询申请记录（加锁）
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT w FROM WithdrawRequest w WHERE w.requestId = :requestId AND w.status = :status")
    Optional<WithdrawRequest> findByRequestIdAndStatusForUpdate(
            @Param("requestId") String requestId, 
            @Param("status") WithdrawRequest.WithdrawStatus status);

    /**
     * 查询待审核申请
     */
    @Query("SELECT w FROM WithdrawRequest w JOIN FETCH w.user WHERE w.status = 'PENDING' ORDER BY w.createTime ASC")
    List<WithdrawRequest> findPendingRequests();

    /**
     * 查询待审核申请（分页）
     */
    Page<WithdrawRequest> findByStatus(WithdrawRequest.WithdrawStatus status, Pageable pageable);

    /**
     * 统计待审核数量
     */
    long countByStatus(WithdrawRequest.WithdrawStatus status);

    /**
     * 查询用户的提现记录
     */
    List<WithdrawRequest> findByUserIdAndStatusOrderByCreateTimeDesc(Long userId, WithdrawRequest.WithdrawStatus status);
}
