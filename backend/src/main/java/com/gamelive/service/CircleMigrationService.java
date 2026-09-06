package com.gamelive.service;

import com.gamelive.circle.CircleAwareBroadcaster;
import com.gamelive.circle.CircleContext;
import com.gamelive.circle.SessionManager;
import com.gamelive.entity.Circle;
import com.gamelive.entity.CircleMember;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 圈层风险防护服务
 *
 * 处理：用户圈归属变更后的历史数据处理、批量迁移、全链路状态更新
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleMigrationService {

    private static final String USER_CIRCLES_KEY = "user:circles:";
    private static final String CIRCLE_MEMBERS_KEY = "circle:members:";

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final RedisTemplate<String, Object> redisTemplate;
    private final CircleAwareBroadcaster broadcaster;

    // ============================================================
    // 风险1：用户改圈后的历史数据残留处理
    // ============================================================

    /**
     * 用户圈归属变更时的历史数据处理
     * 策略：历史评论保持原快照 + 标记已离开
     */
    @Transactional
    public void onUserCircleChanged(Long userId,
                                    Set<String> oldCircles,
                                    Set<String> newCircles) {
        if (oldCircles == null) oldCircles = Collections.emptySet();
        if (newCircles == null) newCircles = Collections.emptySet();

        Set<String> removed = oldCircles.stream()
            .filter(c -> !newCircles.contains(c))
            .collect(Collectors.toSet());

        Set<String> added = newCircles.stream()
            .filter(c -> !oldCircles.contains(c))
            .collect(Collectors.toSet());

        if (removed.isEmpty() && added.isEmpty()) return;

        log.info("用户 {} 圈变更: -{} +{}", userId, removed, added);

        // 1. 标记需要刷新快照的评论（异步处理）
        markCommentsForRefresh(userId);

        // 2. 处理被移出圈的用户在活跃房间的状态
        handleActiveRoomRemoval(userId, removed);

        // 3. 更新缓存
        updateUserCache(userId, added, removed);

        // 4. 强制断开被移出圈的 WebSocket 连接
        broadcaster.forceCircleCheck(userId, String.join(",", removed));
    }

    /**
     * 标记用户的历史评论需要刷新
     */
    private void markCommentsForRefresh(Long userId) {
        // 由 CommentRepository 实现
    }

    /**
     * 处理用户在被移出圈的活跃房间
     */
    private void handleActiveRoomRemoval(Long userId, Set<String> removedCircles) {
        // CircleFlowEffectService 会做全链路处理
    }

    /**
     * 更新 Redis 缓存
     */
    private void updateUserCache(Long userId, Set<String> added, Set<String> removed) {
        String cacheKey = USER_CIRCLES_KEY + userId;
        for (String cid : added) {
            redisTemplate.opsForSet().add(cacheKey, cid);
        }
        for (String cid : removed) {
            redisTemplate.opsForSet().remove(cacheKey, cid);
        }
    }

    // ============================================================
    // 批量迁移用户（B圈部分用户被提出加入A圈）
    // ============================================================

    /**
     * 批量迁移用户
     *
     * @param keepInSource true=用户同时属于两个圈（扩展）, false=真正迁移
     */
    @Transactional
    public void migrateUsers(String sourceCircleId,
                             String targetCircleId,
                             Set<Long> userIds,
                             boolean keepInSource) {
        Circle source = circleRepo.findByCircleIdAndIsActiveTrue(sourceCircleId)
            .orElseThrow(() -> new RuntimeException("源圈不存在"));
        Circle target = circleRepo.findByCircleIdAndIsActiveTrue(targetCircleId)
            .orElseThrow(() -> new RuntimeException("目标圈不存在"));

        Long operatorId = CircleContext.get().getUserId();

        for (Long userId : userIds) {
            // 加入目标圈
            boolean alreadyInTarget = circleMemberRepo
                .existsByCircleIdAndUserIdAndIsActiveTrue(targetCircleId, userId);
            if (!alreadyInTarget) {
                CircleMember newMember = CircleMember.builder()
                    .circleId(targetCircleId)
                    .userId(userId)
                    .memberRole("MEMBER")
                    .invitedBy(operatorId)
                    .build();
                circleMemberRepo.save(newMember);

                // 更新缓存
                String cacheKey = USER_CIRCLES_KEY + userId;
                redisTemplate.opsForSet().add(cacheKey, targetCircleId);
            }

            // 是否从源圈移除
            if (!keepInSource) {
                circleMemberRepo.deactivate(sourceCircleId, userId);
                String cacheKey = USER_CIRCLES_KEY + userId;
                redisTemplate.opsForSet().remove(cacheKey, sourceCircleId);
            }

            // 清除圈成员缓存
            redisTemplate.delete(CIRCLE_MEMBERS_KEY + sourceCircleId);
            redisTemplate.delete(CIRCLE_MEMBERS_KEY + targetCircleId);
        }

        log.info("批量迁移 {} 名用户: {} → {}, keepInSource={}",
            userIds.size(), sourceCircleId, targetCircleId, keepInSource);
    }
}
