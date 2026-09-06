package com.gamelive.repository;

import com.gamelive.entity.CircleMember;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.Set;

@Repository
public interface CircleMemberRepository extends JpaRepository<CircleMember, Long> {

    /**
     * 查询用户所属的所有活跃圈 ID（高频热数据）
     */
    @Query("SELECT cm.circleId FROM CircleMember cm WHERE cm.userId = :userId AND cm.isActive = true")
    Set<String> findActiveCircleIdsByUserId(@Param("userId") Long userId);

    /**
     * 查询圈内所有活跃成员 ID
     */
    @Query("SELECT cm.userId FROM CircleMember cm WHERE cm.circleId = :circleId AND cm.isActive = true")
    Set<Long> findActiveUserIdsByCircleId(@Param("circleId") String circleId);

    List<CircleMember> findByCircleIdAndIsActiveTrue(String circleId);

    Optional<CircleMember> findByCircleIdAndUserId(String circleId, Long userId);

    Optional<CircleMember> findByCircleIdAndUserIdAndIsActiveTrue(String circleId, Long userId);

    boolean existsByCircleIdAndUserIdAndIsActiveTrue(String circleId, Long userId);

    /**
     * 软删除：将成员标记为非活跃
     */
    @Modifying
    @Query("UPDATE CircleMember cm SET cm.isActive = false WHERE cm.circleId = :circleId AND cm.userId = :userId")
    void deactivate(@Param("circleId") String circleId, @Param("userId") Long userId);

    /**
     * 一人一圈约束：使用户退出所有圈（加入新圈前调用）
     */
    @Modifying
    @Query("UPDATE CircleMember cm SET cm.isActive = false WHERE cm.userId = :userId AND cm.isActive = true")
    void deactivateAllByUserId(@Param("userId") Long userId);

    /**
     * 重新激活（用于回滚）
     */
    @Modifying
    @Query("UPDATE CircleMember cm SET cm.isActive = true WHERE cm.circleId = :circleId AND cm.userId = :userId")
    void activate(@Param("circleId") String circleId, @Param("userId") Long userId);

    long countByCircleIdAndIsActiveTrue(String circleId);

    /**
     * 查询用户在圈中的层等级
     */
    @Query("SELECT cm.tier FROM CircleMember cm WHERE cm.circleId = :circleId AND cm.userId = :userId AND cm.isActive = true")
    Optional<Integer> findTierByCircleIdAndUserId(@Param("circleId") String circleId, @Param("userId") Long userId);

    /**
     * 查询圈内所有层等级小于等于指定值的活跃成员 ID
     */
    @Query("SELECT cm.userId FROM CircleMember cm WHERE cm.circleId = :circleId AND cm.isActive = true AND cm.tier <= :maxTier")
    Set<Long> findVisibleUserIdsByCircleIdAndMaxTier(@Param("circleId") String circleId, @Param("maxTier") Integer maxTier);

    /**
     * 更新成员层等级（GM/管理员操作）
     */
    @Modifying
    @Query("UPDATE CircleMember cm SET cm.tier = :tier WHERE cm.circleId = :circleId AND cm.userId = :userId")
    int updateTier(@Param("circleId") String circleId, @Param("userId") Long userId, @Param("tier") Integer tier);
}
