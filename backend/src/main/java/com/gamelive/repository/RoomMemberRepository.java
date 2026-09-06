package com.gamelive.repository;

import com.gamelive.entity.RoomMember;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.util.List;
import java.util.Optional;

/**
 * 房间成员 Repository
 */
@Repository
public interface RoomMemberRepository extends JpaRepository<RoomMember, Long> {

    /**
     * 获取房间所有可见成员（不包含隐身GM）
     */
    @Query("SELECT m FROM RoomMember m WHERE m.room.roomId = :roomId AND m.isOnline = true AND m.isInvisible = false")
    List<RoomMember> findVisibleOnlineMembers(@Param("roomId") String roomId);

    /**
     * 获取房间所有成员（包括隐身成员，用于GM查看）
     */
    @Query("SELECT m FROM RoomMember m WHERE m.room.roomId = :roomId")
    List<RoomMember> findAllMembers(@Param("roomId") String roomId);

    /**
     * 获取用户在房间的成员记录
     */
    Optional<RoomMember> findByRoomRoomIdAndUserId(String roomId, Long userId);

    /**
     * 检查用户是否在房间
     */
    @Query("SELECT CASE WHEN COUNT(m) > 0 THEN true ELSE false END FROM RoomMember m " +
           "WHERE m.room.roomId = :roomId AND m.user.id = :userId AND m.isOnline = true")
    boolean isUserInRoom(@Param("roomId") String roomId, @Param("userId") Long userId);

    /**
     * 获取房间在线人数（不包含隐身成员）
     */
    @Query("SELECT COUNT(m) FROM RoomMember m WHERE m.room.roomId = :roomId AND m.isOnline = true AND m.isInvisible = false")
    long countVisibleOnlineMembers(@Param("roomId") String roomId);

    /**
     * 获取房间在线人数（包括隐身成员）
     */
    @Query("SELECT COUNT(m) FROM RoomMember m WHERE m.room.roomId = :roomId AND m.isOnline = true")
    long countAllOnlineMembers(@Param("roomId") String roomId);

    /**
     * 将用户踢出房间
     */
    @Query("UPDATE RoomMember m SET m.isOnline = false, m.leftByUser = false WHERE m.room.roomId = :roomId AND m.user.id = :userId")
    void kickUser(@Param("roomId") String roomId, @Param("userId") Long userId);

    /**
     * 批量更新用户离线状态
     */
    @Query("UPDATE RoomMember m SET m.isOnline = false WHERE m.room.roomId = :roomId AND m.isOnline = true")
    void offlineAllMembers(@Param("roomId") String roomId);

    /**
     * 获取用户在所有房间的成员记录
     */
    List<RoomMember> findByUserId(Long userId);

    /**
     * 清理用户的所有房间成员记录
     */
    void deleteByUserId(Long userId);
}
