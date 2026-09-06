package com.gamelive.service;

import com.gamelive.dto.response.RoomMemberResponse;
import com.gamelive.entity.Room;
import com.gamelive.entity.RoomGM;
import com.gamelive.entity.RoomMember;
import com.gamelive.entity.User;
import com.gamelive.entity.UserRestriction.RestrictionType;
import com.gamelive.repository.RoomGMRepository;
import com.gamelive.repository.RoomMemberRepository;
import com.gamelive.repository.RoomRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.stream.Collectors;

/**
 * 房间成员服务
 * 
 * 负责：
 * 1. 用户进出房间
 * 2. 隐身逻辑处理
 * 3. 成员列表可见性控制
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class RoomMemberService {

    private final RoomMemberRepository memberRepository;
    private final RoomRepository roomRepository;
    private final UserRepository userRepository;
    private final RoomGMRepository roomGMRepository;
    private final RestrictionService restrictionService;
    private final GMSecurityService gmSecurityService;

    /**
     * 用户加入房间
     */
    @Transactional
    public RoomMember joinRoom(String roomId, User user) {
        var room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        // 检查是否被禁止进入
        if (!restrictionService.canEnterRoom(roomId, user.getId())) {
            throw new RuntimeException("You are banned from entering this room");
        }

        // 检查是否已是成员
        Optional<RoomMember> existing = memberRepository.findByRoomRoomIdAndUserId(roomId, user.getId());
        
        if (existing.isPresent()) {
            RoomMember member = existing.get();
            member.setIsOnline(true);
            member.setLeftByUser(true);
            member.setJoinTime(LocalDateTime.now());
            return memberRepository.save(member);
        }

        // 创建新成员记录
        // 检查是否是GM，如果是则设为隐身
        boolean isGM = gmSecurityService.isGM(roomId, user.getId());
        boolean isInvisible = isGM && !isAnchorGM(roomId, user.getId());

        RoomMember member = RoomMember.builder()
                .room(room)
                .user(user)
                .memberType(isGM ? RoomMember.MemberType.GM : RoomMember.MemberType.NORMAL)
                .isInvisible(isInvisible)
                .isOnline(true)
                .leftByUser(true)
                .build();

        RoomMember saved = memberRepository.save(member);
        
        // 更新房间在线人数
        room.setCurrentOnline((int) memberRepository.countVisibleOnlineMembers(roomId));
        roomRepository.save(room);

        log.info("User {} joined room {} (invisible: {})", user.getUsername(), roomId, isInvisible);
        return saved;
    }

    /**
     * 用户离开房间
     */
    @Transactional
    public void leaveRoom(String roomId, User user) {
        var memberOpt = memberRepository.findByRoomRoomIdAndUserId(roomId, user.getId());
        if (memberOpt.isEmpty()) {
            return;
        }

        RoomMember member = memberOpt.get();
        member.setIsOnline(false);
        member.setLeftByUser(true);
        memberRepository.save(member);

        // 更新房间在线人数
        var room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room != null) {
            room.setCurrentOnline((int) memberRepository.countVisibleOnlineMembers(roomId));
            roomRepository.save(room);
        }

        log.info("User {} left room {}", user.getUsername(), roomId);
    }

    /**
     * 踢出用户
     */
    @Transactional
    public void kickUser(String roomId, Long targetUserId, Long gmUserId) {
        // 检查GM权限
        if (!gmSecurityService.canKick(roomId, gmUserId)) {
            throw new RuntimeException("No permission to kick users");
        }

        // 不能踢GM
        if (gmSecurityService.isGM(roomId, targetUserId)) {
            throw new RuntimeException("Cannot kick another GM");
        }

        // 不能踢主播
        var room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room != null && room.getAnchor().getId().equals(targetUserId)) {
            throw new RuntimeException("Cannot kick the anchor");
        }

        // 移除成员
        memberRepository.kickUser(roomId, targetUserId);
        
        // 更新房间在线人数
        room.setCurrentOnline((int) memberRepository.countVisibleOnlineMembers(roomId));
        roomRepository.save(room);

        log.info("User {} kicked from room {} by GM {}", targetUserId, roomId, gmUserId);
    }

    /**
     * 获取房间可见成员列表（对普通用户）
     */
    public List<RoomMemberResponse> getVisibleMembers(String roomId, Long viewerId) {
        List<RoomMember> members = memberRepository.findVisibleOnlineMembers(roomId);
        
        // 检查查看者是否是GM
        boolean isViewerGM = gmSecurityService.isGM(roomId, viewerId);
        
        return members.stream()
                .map(m -> RoomMemberResponse.fromEntity(m, isViewerGM))
                .collect(Collectors.toList());
    }

    /**
     * 获取房间所有成员列表（对GM可见）
     */
    public List<RoomMemberResponse> getAllMembers(String roomId, Long viewerId) {
        // 验证查看者权限
        if (!gmSecurityService.canViewHidden(roomId, viewerId)) {
            throw new RuntimeException("No permission to view hidden members");
        }

        List<RoomMember> members = memberRepository.findAllMembers(roomId);
        return members.stream()
                .map(m -> RoomMemberResponse.fromEntity(m, true))
                .collect(Collectors.toList());
    }

    /**
     * 获取用户在房间的成员信息
     */
    public Optional<RoomMember> getMemberInfo(String roomId, Long userId) {
        return memberRepository.findByRoomRoomIdAndUserId(roomId, userId);
    }

    /**
     * 更新用户活跃时间
     */
    @Transactional
    public void updateActivity(String roomId, Long userId) {
        memberRepository.findByRoomRoomIdAndUserId(roomId, userId)
                .ifPresent(member -> {
                    member.setLastActiveTime(LocalDateTime.now());
                    memberRepository.save(member);
                });
    }

    /**
     * 检查用户是否在房间
     */
    public boolean isUserInRoom(String roomId, Long userId) {
        return memberRepository.isUserInRoom(roomId, userId);
    }

    /**
     * 获取用户在所有房间的成员记录
     */
    public List<RoomMember> getUserRooms(Long userId) {
        return memberRepository.findByUserId(userId);
    }

    /**
     * 判断是否是房主GM
     */
    private boolean isAnchorGM(String roomId, Long userId) {
        var room = roomRepository.findByRoomId(roomId).orElse(null);
        return room != null && room.getAnchor().getId().equals(userId);
    }

    /**
     * 清理用户所有房间记录（账号注销时调用）
     */
    @Transactional
    public void cleanupUserRooms(Long userId) {
        memberRepository.deleteByUserId(userId);
    }

    /**
     * 房间所有人离线（房间关闭时调用）
     */
    @Transactional
    public void offlineAllMembers(String roomId) {
        memberRepository.offlineAllMembers(roomId);
    }
}
