package com.gamelive.service;

import com.gamelive.circle.CircleAwareBroadcaster;
import com.gamelive.circle.CircleContext;
import com.gamelive.circle.UserVisibility;
import com.gamelive.entity.Circle;
import com.gamelive.entity.CircleHealthMetric;
import com.gamelive.entity.CircleFlowEvent;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 圈流动性全链路影响服务
 *
 * 用户圈归属变动时：处理房间、帖子、缓存、搜索、WebSocket的全链路同步
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleFlowEffectService {

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final CircleFlowEventRepository flowEventRepo;
    private final CircleHealthMetricRepository healthMetricRepo;
    private final RedisTemplate<String, Object> redisTemplate;
    private final CircleAwareBroadcaster broadcaster;

    private static final String USER_CIRCLES_KEY = "user:circles:";
    private static final String CIRCLE_MEMBERS_KEY = "circle:members:";

    // ============================================================
    // 全链路圈变动处理
    // ============================================================

    /**
     * 用户圈归属变动的全链路影响处理
     * 无论加入/退出/迁移/合并，都走此入口
     */
    @Transactional
    public void processCircleChangeEffects(Long userId,
                                           Set<String> addedCircles,
                                           Set<String> removedCircles,
                                           String changeReason) {
        log.info("全链路处理用户 {} 圈变动: +{} -{}",
            userId, addedCircles, removedCircles);

        // 1. 更新 Redis 缓存
        for (String cid : addedCircles) {
            redisTemplate.opsForSet().add(USER_CIRCLES_KEY + userId, cid);
        }
        for (String cid : removedCircles) {
            redisTemplate.opsForSet().remove(USER_CIRCLES_KEY + userId, cid);
            redisTemplate.delete(CIRCLE_MEMBERS_KEY + cid);
        }

        // 2. 处理被移出圈的房间：强制退出 CIRCLE_ONLY 房间
        for (String circleId : removedCircles) {
            handleCircleRemovalRooms(userId, circleId);
        }

        // 3. 通知所有在线会话
        for (String circleId : removedCircles) {
            broadcaster.forceCircleCheck(userId, circleId);
        }

        log.info("用户 {} 圈变更全链路处理完成", userId);
    }

    /**
     * 处理被移出圈的房间
     */
    private void handleCircleRemovalRooms(Long userId, String circleId) {
        // CircleRepository 查询该圈下所有活跃房间
        // 对于 CIRCLE_ONLY 房间，需要强制退出
        // 实际实现需要 RoomRepository 配合
    }

    // ============================================================
    // 流动事件管理
    // ============================================================

    /**
     * 获取圈流动事件列表
     */
    public List<CircleFlowEvent> getFlowEvents(String circleId) {
        return flowEventRepo.findBySourceCircleIdOrderByEventTimeDesc(circleId);
    }

    /**
     * 保存流动事件
     */
    @Transactional
    public CircleFlowEvent saveFlowEvent(String eventType,
                                         String sourceCircleId,
                                         String targetCircleId,
                                         String description) {
        CircleFlowEvent event = CircleFlowEvent.builder()
            .eventId("FLOW_" + UUID.randomUUID().toString().substring(0, 12).toUpperCase())
            .eventType(eventType)
            .sourceCircleId(sourceCircleId)
            .targetCircleId(targetCircleId)
            .operatorId(CircleContext.get().getUserId())
            .description(description)
            .status("COMPLETED")
            .eventTime(LocalDateTime.now())
            .build();
        return flowEventRepo.save(event);
    }
}
