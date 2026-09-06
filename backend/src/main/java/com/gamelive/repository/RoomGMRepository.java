package com.gamelive.repository;

import com.gamelive.entity.RoomGM;
import com.gamelive.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

/**
 * 房间GM Repository
 */
@Repository
public interface RoomGMRepository extends JpaRepository<RoomGM, Long> {

    /**
     * 获取房间所有启用的GM
     */
    @Query("SELECT g FROM RoomGM g WHERE g.room.roomId = :roomId AND g.enabled = true " +
           "AND g.effectiveTime <= :now AND (g.expireTime IS NULL OR g.expireTime > :now)")
    List<RoomGM> findActiveGMsByRoomId(@Param("roomId") String roomId, @Param("now") LocalDateTime now);

    /**
     * 检查用户是否是房间的GM
     */
    @Query("SELECT CASE WHEN COUNT(g) > 0 THEN true ELSE false END FROM RoomGM g " +
           "WHERE g.room.roomId = :roomId AND g.user.id = :userId AND g.enabled = true " +
           "AND g.effectiveTime <= :now AND (g.expireTime IS NULL OR g.expireTime > :now)")
    boolean isUserGMInRoom(@Param("roomId") String roomId, @Param("userId") Long userId, @Param("now") LocalDateTime now);

    /**
     * 获取用户在某房间的GM记录
     */
    Optional<RoomGM> findByRoomRoomIdAndUserId(String roomId, Long userId);

    /**
     * 获取用户成为GM的所有房间
     */
    List<RoomGM> findByUserAndEnabledTrue(User user);

    /**
     * 获取房间的System类型GM（每个房间唯一）
     */
    Optional<RoomGM> findByRoomRoomIdAndGmType(String roomId, RoomGM.GMType gmType);

    /**
     * 检查用户是否具有特定权限
     */
    @Query(value = "SELECT CASE WHEN COUNT(g) > 0 THEN true ELSE false END FROM room_gms g " +
           "WHERE g.room_id = :roomId AND g.user_id = :userId AND g.enabled = true " +
           "AND g.effective_time <= :now AND (g.expire_time IS NULL OR g.expire_time > :now) " +
           "AND JSON_CONTAINS(g.permissions, :permission)", nativeQuery = true)
    boolean hasPermission(@Param("roomId") String roomId, @Param("userId") Long userId, 
                          @Param("now") LocalDateTime now, @Param("permission") String permission);

    /**
     * 删除房间所有GM（用于房间销毁）
     */
    void deleteByRoomRoomId(String roomId);

    /**
     * 统计房间GM数量
     */
    @Query("SELECT COUNT(g) FROM RoomGM g WHERE g.room.roomId = :roomId AND g.enabled = true")
    long countActiveGMsByRoomId(@Param("roomId") String roomId);
}
