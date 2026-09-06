package com.gamelive.service;

import com.gamelive.entity.RoomGM;
import com.gamelive.entity.User;
import com.gamelive.entity.UserRestriction.RestrictionType;
import com.gamelive.repository.RoomGMRepository;
import com.gamelive.repository.RoomRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDateTime;
import java.util.List;

/**
 * GM管理服务
 * 
 * 负责：
 * 1. 创建房间时自动创建系统GM
 * 2. GM的任命和撤销
 * 3. GM权限管理
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GMLogService {

    private final RoomGMRepository roomGMRepository;
    private final RoomRepository roomRepository;
    private final UserRepository userRepository;
    private final GMSecurityService gmSecurityService;

    /**
     * 为房间创建系统GM
     * 
     * 每个房间创建时会自动创建一个系统GM账号，
     * 这个GM对所有用户不可见，但可以执行房间管理操作
     */
    @Transactional
    public RoomGM createSystemGM(String roomId, User systemUser) {
        // 检查是否已存在系统GM
        var existingGM = roomGMRepository.findByRoomRoomIdAndGmType(roomId, RoomGM.GMType.SYSTEM);
        if (existingGM.isPresent()) {
            log.info("Room {} already has system GM, skipping creation", roomId);
            return existingGM.get();
        }

        var room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));

        RoomGM systemGM = RoomGM.builder()
                .room(room)
                .user(systemUser)
                .gmType(RoomGM.GMType.SYSTEM)
                .permissions(GMSecurityService.DEFAULT_GM_PERMISSIONS)
                .effectiveTime(LocalDateTime.now())
                .enabled(true)
                .build();

        RoomGM savedGM = roomGMRepository.save(systemGM);
        log.info("Created system GM for room {} with user {}", roomId, systemUser.getUsername());
        return savedGM;
    }

    /**
     * 为房主创建GM身份
     */
    @Transactional
    public RoomGM createAnchorGM(String roomId, User anchor) {
        var room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));

        // 检查是否已是GM
        var existingGM = roomGMRepository.findByRoomRoomIdAndUserId(roomId, anchor.getId());
        if (existingGM.isPresent()) {
            RoomGM gm = existingGM.get();
            // 如果不是ANCHOR类型，更新为ANCHOR
            if (gm.getGmType() != RoomGM.GMType.ANCHOR) {
                gm.setGmType(RoomGM.GMType.ANCHOR);
                gm.setPermissions(GMSecurityService.ANCHOR_GM_PERMISSIONS);
                return roomGMRepository.save(gm);
            }
            return gm;
        }

        RoomGM anchorGM = RoomGM.builder()
                .room(room)
                .user(anchor)
                .gmType(RoomGM.GMType.ANCHOR)
                .permissions(GMSecurityService.ANCHOR_GM_PERMISSIONS)
                .effectiveTime(LocalDateTime.now())
                .enabled(true)
                .build();

        RoomGM savedGM = roomGMRepository.save(anchorGM);
        log.info("Created anchor GM for room {} with user {}", roomId, anchor.getUsername());
        return savedGM;
    }

    /**
     * 任命用户为GM
     */
    @Transactional
    public RoomGM appointGM(String roomId, User targetUser, User appointedBy, 
                            List<String> permissions, LocalDateTime expireTime) {
        var room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));

        // 检查权限（只有现有GM或管理员可以任命）
        if (appointedBy.getRole() != User.UserRole.ADMIN && 
            !gmSecurityService.canManageGM(roomId, appointedBy.getId())) {
            throw new RuntimeException("No permission to appoint GM");
        }

        // 检查目标用户是否已在房间
        if (!roomRepository.existsByRoomId(roomId)) {
            throw new RuntimeException("Room does not exist");
        }

        // 构建权限JSON
        String permJson = buildPermissionsJson(permissions);

        RoomGM newGM = RoomGM.builder()
                .room(room)
                .user(targetUser)
                .gmType(RoomGM.GMType.APPOINTED)
                .permissions(permJson)
                .appointedBy(appointedBy)
                .effectiveTime(LocalDateTime.now())
                .expireTime(expireTime)
                .enabled(true)
                .build();

        RoomGM savedGM = roomGMRepository.save(newGM);
        log.info("User {} appointed {} as GM in room {}", 
                appointedBy.getUsername(), targetUser.getUsername(), roomId);
        return savedGM;
    }

    /**
     * 撤销GM身份
     */
    @Transactional
    public void revokeGM(String roomId, Long targetUserId, User operator) {
        // 检查权限
        if (operator.getRole() != User.UserRole.ADMIN && 
            !gmSecurityService.canManageGM(roomId, operator.getId())) {
            throw new RuntimeException("No permission to revoke GM");
        }

        var gmOpt = roomGMRepository.findByRoomRoomIdAndUserId(roomId, targetUserId);
        if (gmOpt.isEmpty()) {
            throw new RuntimeException("User is not a GM in this room");
        }

        RoomGM gm = gmOpt.get();
        
        // 不能撤销系统GM
        if (gm.getGmType() == RoomGM.GMType.SYSTEM) {
            throw new RuntimeException("Cannot revoke system GM");
        }

        gm.setEnabled(false);
        roomGMRepository.save(gm);
        log.info("GM {} revoked by {} in room {}", targetUserId, operator.getUsername(), roomId);
    }

    /**
     * 更新GM权限
     */
    @Transactional
    public RoomGM updateGMPermissions(String roomId, Long targetUserId, 
                                      List<String> permissions, User operator) {
        // 检查权限
        if (operator.getRole() != User.UserRole.ADMIN && 
            !gmSecurityService.canManageGM(roomId, operator.getId())) {
            throw new RuntimeException("No permission to update GM permissions");
        }

        var gmOpt = roomGMRepository.findByRoomRoomIdAndUserId(roomId, targetUserId);
        if (gmOpt.isEmpty()) {
            throw new RuntimeException("User is not a GM in this room");
        }

        RoomGM gm = gmOpt.get();
        gm.setPermissions(buildPermissionsJson(permissions));
        return roomGMRepository.save(gm);
    }

    /**
     * 获取房间所有GM（用于GM管理界面）
     */
    public List<RoomGM> getRoomGMs(String roomId) {
        return roomGMRepository.findActiveGMsByRoomId(roomId, LocalDateTime.now());
    }

    /**
     * 构建权限JSON字符串
     */
    private String buildPermissionsJson(List<String> permissions) {
        if (permissions == null || permissions.isEmpty()) {
            return "[\"KICK\", \"MUTE\"]"; // 默认权限
        }
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < permissions.size(); i++) {
            if (i > 0) sb.append(", ");
            sb.append("\"").append(permissions.get(i)).append("\"");
        }
        sb.append("]");
        return sb.toString();
    }

    /**
     * 清理过期的GM记录
     */
    @Transactional
    public int cleanupExpiredGMs() {
        List<RoomGM> allGMs = roomGMRepository.findAll();
        int count = 0;
        LocalDateTime now = LocalDateTime.now();
        
        for (RoomGM gm : allGMs) {
            if (gm.getEnabled() && gm.getExpireTime() != null && gm.getExpireTime().isBefore(now)) {
                gm.setEnabled(false);
                roomGMRepository.save(gm);
                count++;
            }
        }
        
        if (count > 0) {
            log.info("Cleaned up {} expired GM records", count);
        }
        return count;
    }
}
