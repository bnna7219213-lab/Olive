package com.gamelive.service;

import com.gamelive.entity.RoomGM;
import com.gamelive.entity.User;
import com.gamelive.repository.RoomGMRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import java.time.LocalDateTime;
import java.util.List;

/**
 * GM安全检查服务
 * 
 * 提供GM权限验证的公共方法，供其他服务调用
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GMSecurityService {

    private final RoomGMRepository roomGMRepository;

    // GM权限常量
    public static final String PERM_KICK = "\"KICK\"";
    public static final String PERM_MUTE = "\"MUTE\"";
    public static final String PERM_BAN_GIFT = "\"BAN_GIFT\"";
    public static final String PERM_BAN_MIC = "\"BAN_MIC\"";
    public static final String PERM_MANAGE_GM = "\"MANAGE_GM\"";
    public static final String PERM_VIEW_HIDDEN = "\"VIEW_HIDDEN\"";
    public static final String PERM_BAN_ENTER = "\"BAN_ENTER\"";
    public static final String PERM_ALL = "\"ALL\"";

    // 默认GM权限（系统GM）
    public static final String DEFAULT_GM_PERMISSIONS = "[\"KICK\", \"MUTE\", \"BAN_GIFT\", \"BAN_MIC\", \"VIEW_HIDDEN\", \"BAN_ENTER\"]";

    // 房主GM权限（可管理其他GM）
    public static final String ANCHOR_GM_PERMISSIONS = "[\"KICK\", \"MUTE\", \"BAN_GIFT\", \"BAN_MIC\", \"MANAGE_GM\", \"VIEW_HIDDEN\", \"BAN_ENTER\"]";

    /**
     * 检查用户是否是房间的GM
     */
    public boolean isGM(String roomId, Long userId) {
        return roomGMRepository.isUserGMInRoom(roomId, userId, LocalDateTime.now());
    }

    /**
     * 检查用户是否是系统GM
     */
    public boolean isSystemGM(String roomId, Long userId) {
        var optGM = roomGMRepository.findByRoomRoomIdAndUserId(roomId, userId);
        return optGM.isPresent() && optGM.get().getGmType() == RoomGM.GMType.SYSTEM;
    }

    /**
     * 检查用户是否具有特定权限
     */
    public boolean hasPermission(String roomId, Long userId, String permission) {
        // 检查是否拥有ALL权限
        if (roomGMRepository.hasPermission(roomId, userId, LocalDateTime.now(), PERM_ALL)) {
            return true;
        }
        return roomGMRepository.hasPermission(roomId, userId, LocalDateTime.now(), permission);
    }

    /**
     * 检查是否可以踢人
     */
    public boolean canKick(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_KICK);
    }

    /**
     * 检查是否可以禁言
     */
    public boolean canMute(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_MUTE);
    }

    /**
     * 检查是否可以禁止送礼
     */
    public boolean canBanGift(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_BAN_GIFT);
    }

    /**
     * 检查是否可以禁止上麦
     */
    public boolean canBanMic(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_BAN_MIC);
    }

    /**
     * 检查是否可以管理GM
     */
    public boolean canManageGM(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_MANAGE_GM);
    }

    /**
     * 检查是否可以查看隐身用户
     */
    public boolean canViewHidden(String roomId, Long userId) {
        return hasPermission(roomId, userId, PERM_VIEW_HIDDEN);
    }

    /**
     * 获取用户在房间的GM信息
     */
    public RoomGM getGMInfo(String roomId, Long userId) {
        return roomGMRepository.findByRoomRoomIdAndUserId(roomId, userId).orElse(null);
    }

    /**
     * 获取房间所有活跃GM
     */
    public List<RoomGM> getActiveGMs(String roomId) {
        return roomGMRepository.findActiveGMsByRoomId(roomId, LocalDateTime.now());
    }

    /**
     * 获取用户在所有房间的GM身份
     */
    public List<RoomGM> getUserGMs(User user) {
        return roomGMRepository.findByUserAndEnabledTrue(user);
    }
}
