package com.gamelive.service;

import com.gamelive.dto.response.CircleMemberResponse;
import com.gamelive.entity.CircleMember;
import com.gamelive.entity.User;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;
import java.util.stream.Collectors;

/**
 * 圈层（Tier）可见性服务
 *
 * <p>核心概念：圈内成员有层级之分，层 N 可见 1..N 层，不可见 N+1 及以上。
 * GM（房间隐形管理员）不受圈层限制，可见全部。</p>
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleTierVisibilityService {

    private final CircleMemberRepository circleMemberRepo;
    private final CircleRepository circleRepo;
    private final UserRepository userRepo;

    /**
     * 获取当前用户在指定圈中的层等级
     */
    public int getUserTier(String circleId, Long userId) {
        if (userId == null) return 0;
        return circleMemberRepo.findTierByCircleIdAndUserId(circleId, userId)
            .orElse(1);
    }

    /**
     * 当前用户在指定圈是否因圈层限制看不到目标成员
     *
     * @return true = 不可见（被圈层遮挡）
     */
    public boolean isHiddenByTier(String circleId, Long viewerId, Long targetUserId) {
        if (viewerId == null || targetUserId == null) return false;
        // 自己始终可见
        if (viewerId.equals(targetUserId)) return false;

        int viewerTier = getUserTier(circleId, viewerId);
        int targetTier = getUserTier(circleId, targetUserId);

        // 层 N 只能看到层 1..N，看不到 N+1 及以上
        return targetTier > viewerTier;
    }

    /**
     * 过滤当前用户在圈中可见的成员列表（按 tier 累加可见规则）
     * GM 无视圈层限制
     */
    public List<CircleMemberResponse> filterVisibleMembers(
            String circleId, List<CircleMember> allMembers, Long viewerId) {

        // GM 不受圈层限制
        if (viewerId != null && isGMInCircle(circleId, viewerId)) {
            return buildMemberResponses(allMembers);
        }

        int viewerTier = getUserTier(circleId, viewerId);

        // 我的视角可见：tier <= viewerTier 的成员 + 我自己
        Set<Long> visibleIds = allMembers.stream()
            .filter(m -> {
                int targetTier = m.getTier() != null ? m.getTier() : 1;
                boolean isSelf = m.getUserId().equals(viewerId);
                return isSelf || targetTier <= viewerTier;
            })
            .map(CircleMember::getUserId)
            .collect(Collectors.toSet());

        List<CircleMember> filtered = allMembers.stream()
            .filter(m -> visibleIds.contains(m.getUserId()))
            .toList();

        return buildMemberResponses(filtered);
    }

    /**
     * 设置成员圈层等级（仅圈主/管理员/GM 可操作）
     */
    @Transactional
    public void setMemberTier(String circleId, Long operatorId, Long targetUserId, Integer newTier) {
        if (newTier < 1 || newTier > 100) {
            throw new IllegalArgumentException("圈层等级必须在 1~100 之间");
        }

        // 不能操作自己
        if (operatorId.equals(targetUserId)) {
            throw new SecurityException("不能修改自己的圈层等级");
        }

        int affected = circleMemberRepo.updateTier(circleId, targetUserId, newTier);
        if (affected == 0) {
            throw new RuntimeException("目标用户不在圈内或非活跃状态");
        }

        log.info("Circle {}: user {} tier -> {} (by operator {})", circleId, targetUserId, newTier, operatorId);
    }

    /**
     * 判断用户是否该圈所属房间的 GM（GM 不受圈层限制）
     */
    private boolean isGMInCircle(String circleId, Long userId) {
        // 1. 圈主和 ADMIN 也突破圈层限制
        return circleMemberRepo.findByCircleIdAndUserIdAndIsActiveTrue(circleId, userId)
            .map(m -> {
                CircleMember.MemberRole role = m.getMemberRole();
                return role == CircleMember.MemberRole.OWNER || role == CircleMember.MemberRole.ADMIN;
            })
            .orElse(false);
    }

    private List<CircleMemberResponse> buildMemberResponses(List<CircleMember> members) {
        List<CircleMemberResponse> result = new ArrayList<>();
        for (CircleMember m : members) {
            userRepo.findById(m.getUserId()).ifPresent(user -> {
                result.add(CircleMemberResponse.builder()
                    .userId(user.getId())
                    .username(user.getUsername())
                    .nickname(user.getNickname())
                    .avatar(user.getAvatar())
                    .memberRole(m.getMemberRole().name())
                    .tier(m.getTier() != null ? m.getTier() : 1)
                    .joinTime(m.getJoinTime())
                    .build());
            });
        }
        return result;
    }
}
