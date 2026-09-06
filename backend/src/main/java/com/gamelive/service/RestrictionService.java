package com.gamelive.service;

import com.gamelive.dto.request.RestrictUserRequest;
import com.gamelive.entity.RoomGM;
import com.gamelive.entity.User;
import com.gamelive.entity.UserRestriction;
import com.gamelive.entity.UserRestriction.RestrictionType;
import com.gamelive.repository.RoomMemberRepository;
import com.gamelive.repository.RoomRepository;
import com.gamelive.repository.UserRepository;
import com.gamelive.repository.UserRestrictionRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 用户限制服务
 * 
 * 负责处理用户在房间内的各种限制操作
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class RestrictionService {

    private final UserRestrictionRepository restrictionRepository;
    private final RoomMemberRepository memberRepository;
    private final RoomRepository roomRepository;
    private final UserRepository userRepository;
    private final GMSecurityService gmSecurityService;

    /**
     * 对用户添加限制
     */
    @Transactional
    public UserRestriction addRestriction(String roomId, Long targetUserId, 
                                         RestrictUserRequest request, RoomGM gm) {
        // 验证权限
        if (!hasRestrictionPermission(roomId, gm.getUser().getId(), request.getRestrictionType())) {
            throw new RuntimeException("No permission to apply this restriction");
        }

        var user = userRepository.findById(targetUserId)
                .orElseThrow(() -> new RuntimeException("User not found"));
        var room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        // 检查是否已有相同类型的活跃限制
        var existing = restrictionRepository.findByUserIdAndRoomRoomIdAndRestrictionTypeAndLiftedFalse(
                targetUserId, roomId, request.getRestrictionType());
        
        if (existing.isPresent()) {
            throw new RuntimeException("User already has this restriction active");
        }

        // 创建限制记录
        UserRestriction restriction = UserRestriction.builder()
                .user(user)
                .room(room)
                .gm(gm)
                .restrictionType(request.getRestrictionType())
                .reason(request.getReason())
                .startTime(LocalDateTime.now())
                .expireTime(request.calculateExpireTime())
                .lifted(false)
                .build();

        UserRestriction saved = restrictionRepository.save(restriction);
        
        // 如果是踢出，直接让用户离线
        if (request.getRestrictionType() == RestrictionType.KICK) {
            memberRepository.kickUser(roomId, targetUserId);
        }

        log.info("Restriction {} applied to user {} in room {} by GM {}", 
                request.getRestrictionType(), targetUserId, roomId, gm.getUser().getUsername());
        
        return saved;
    }

    /**
     * 解除用户限制
     */
    @Transactional
    public void liftRestriction(Long restrictionId, User operator) {
        var restriction = restrictionRepository.findById(restrictionId)
                .orElseThrow(() -> new RuntimeException("Restriction not found"));

        // 验证权限（只有设置的GM或管理员可以解除）
        if (operator.getRole() != User.UserRole.ADMIN &&
            (restriction.getGm() == null || 
             restriction.getGm().getUser().getId() != operator.getId())) {
            throw new RuntimeException("No permission to lift this restriction");
        }

        restriction.setLifted(true);
        restriction.setLiftedBy(operator);
        restriction.setLiftedTime(LocalDateTime.now());
        restrictionRepository.save(restriction);

        log.info("Restriction {} lifted by user {}", restrictionId, operator.getUsername());
    }

    /**
     * 检查用户是否有特定限制
     */
    public boolean hasRestriction(String roomId, Long userId, RestrictionType type) {
        return restrictionRepository.hasActiveRestriction(
                userId, roomId, type, LocalDateTime.now());
    }

    /**
     * 获取用户在房间的所有活跃限制
     */
    public List<UserRestriction> getActiveRestrictions(String roomId, Long userId) {
        return restrictionRepository.findActiveRestrictions(userId, roomId, LocalDateTime.now());
    }

    /**
     * 获取房间内所有活跃限制
     */
    public List<UserRestriction> getRoomRestrictions(String roomId) {
        return restrictionRepository.findRoomActiveRestrictions(roomId, LocalDateTime.now());
    }

    /**
     * 验证用户是否可以执行某操作
     */
    public boolean canUserPerformAction(String roomId, Long userId, RestrictionType requiredPermission) {
        // 首先检查是否有相关限制
        if (hasRestriction(roomId, userId, requiredPermission)) {
            return false;
        }
        
        // 如果是发礼物，检查是否有BAN_GIFT限制
        if (requiredPermission == RestrictionType.BAN_GIFT) {
            return !hasRestriction(roomId, userId, RestrictionType.BAN_GIFT);
        }
        
        // 如果是上麦，检查是否有BAN_MIC限制
        if (requiredPermission == RestrictionType.BAN_MIC) {
            return !hasRestriction(roomId, userId, RestrictionType.BAN_MIC);
        }
        
        return true;
    }

    /**
     * 检查进入房间限制
     */
    public boolean canEnterRoom(String roomId, Long userId) {
        return !hasRestriction(roomId, userId, RestrictionType.BAN_ENTER);
    }

    /**
     * 获取用户在特定房间被某GM设置的所有限制
     */
    public List<UserRestriction> getRestrictionsByGM(Long gmId) {
        var gmOpt = restrictionRepository.findById(gmId);
        if (gmOpt.isEmpty()) {
            return List.of();
        }
        var gm = gmOpt.get();
        return restrictionRepository.findByRoomRoomIdAndGmId(
                gm.getRoom().getRoomId(), gm.getUser().getId());
    }

    /**
     * 清理过期限制
     */
    @Transactional
    public int cleanupExpiredRestrictions() {
        List<UserRestriction> expired = restrictionRepository.findExpiredRestrictions(LocalDateTime.now());
        for (UserRestriction r : expired) {
            r.setLifted(true);
            restrictionRepository.save(r);
        }
        if (!expired.isEmpty()) {
            log.info("Cleaned up {} expired restrictions", expired.size());
        }
        return expired.size();
    }

    /**
     * 检查GM是否有执行特定限制的权限
     */
    private boolean hasRestrictionPermission(String roomId, Long gmUserId, RestrictionType type) {
        switch (type) {
            case KICK:
                return gmSecurityService.canKick(roomId, gmUserId);
            case MUTE:
                return gmSecurityService.canMute(roomId, gmUserId);
            case BAN_GIFT:
                return gmSecurityService.canBanGift(roomId, gmUserId);
            case BAN_MIC:
                return gmSecurityService.canBanMic(roomId, gmUserId);
            case BAN_ENTER:
                return gmSecurityService.canViewHidden(roomId, gmUserId); // 需要高级权限
            default:
                return false;
        }
    }
}
