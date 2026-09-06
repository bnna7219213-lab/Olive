package com.gamelive.repository;

import com.gamelive.entity.UserRestriction;
import com.gamelive.entity.UserRestriction.RestrictionType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

/**
 * 用户限制 Repository
 */
@Repository
public interface UserRestrictionRepository extends JpaRepository<UserRestriction, Long> {

    /**
     * 获取用户在房间的所有活跃限制
     */
    @Query("SELECT r FROM UserRestriction r WHERE r.user.id = :userId AND r.room.roomId = :roomId " +
           "AND r.lifted = false AND r.startTime <= :now " +
           "AND (r.expireTime IS NULL OR r.expireTime > :now)")
    List<UserRestriction> findActiveRestrictions(
            @Param("userId") Long userId, 
            @Param("roomId") String roomId,
            @Param("now") LocalDateTime now);

    /**
     * 检查用户是否有特定类型的活跃限制
     */
    @Query("SELECT CASE WHEN COUNT(r) > 0 THEN true ELSE false END FROM UserRestriction r " +
           "WHERE r.user.id = :userId AND r.room.roomId = :roomId " +
           "AND r.restrictionType = :type AND r.lifted = false " +
           "AND r.startTime <= :now AND (r.expireTime IS NULL OR r.expireTime > :now)")
    boolean hasActiveRestriction(
            @Param("userId") Long userId,
            @Param("roomId") String roomId,
            @Param("type") RestrictionType type,
            @Param("now") LocalDateTime now);

    /**
     * 获取用户在特定房间被某GM设置的所有限制
     */
    List<UserRestriction> findByRoomRoomIdAndGmId(String roomId, Long gmId);

    /**
     * 获取房间内所有活跃限制（用于GM查看）
     */
    @Query("SELECT r FROM UserRestriction r WHERE r.room.roomId = :roomId " +
           "AND r.lifted = false AND (r.expireTime IS NULL OR r.expireTime > :now)")
    List<UserRestriction> findRoomActiveRestrictions(@Param("roomId") String roomId, @Param("now") LocalDateTime now);

    /**
     * 获取用户被限制的历史记录
     */
    List<UserRestriction> findByUserIdOrderByCreateTimeDesc(Long userId);

    /**
     * 查找特定类型的活跃限制
     */
    Optional<UserRestriction> findByUserIdAndRoomRoomIdAndRestrictionTypeAndLiftedFalse(
            Long userId, String roomId, RestrictionType type);

    /**
     * 清理过期限制（定时任务调用）
     */
    @Query("SELECT r FROM UserRestriction r WHERE r.expireTime < :now AND r.lifted = false")
    List<UserRestriction> findExpiredRestrictions(@Param("now") LocalDateTime now);

    /**
     * 统计用户在某房间的累计限制次数
     */
    @Query("SELECT COUNT(r) FROM UserRestriction r WHERE r.user.id = :userId AND r.room.roomId = :roomId")
    long countUserRestrictionsInRoom(@Param("userId") Long userId, @Param("roomId") String roomId);
}
