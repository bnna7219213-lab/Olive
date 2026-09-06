package com.gamelive.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 圈层缓存一致性服务
 *
 * 处理：缓存击穿、缓存不一致、关键操作同步清缓存
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleCacheService {

    private static final String USER_CIRCLES_KEY = "user:circles:";
    private static final String CIRCLE_MEMBERS_KEY = "circle:members:";
    private static final String ROOM_CIRCLE_KEY = "room:circle:";
    private static final String POST_CIRCLE_KEY = "post:circle:";
    private static final long DEFAULT_TTL = 300L;

    private final RedisTemplate<String, Object> redisTemplate;

    // ============================================================
    // 用户圈列表缓存
    // ============================================================

    /**
     * 获取用户圈列表（缓存）
     */
    public Set<Object> getUserCircles(Long userId) {
        String key = USER_CIRCLES_KEY + userId;
        return redisTemplate.opsForSet().members(key);
    }

    /**
     * 添加用户到圈（同步更新缓存）
     */
    public void addUserToCircle(Long userId, String circleId) {
        String key = USER_CIRCLES_KEY + userId;
        redisTemplate.opsForSet().add(key, circleId);
        redisTemplate.expire(key, Duration.ofSeconds(DEFAULT_TTL));
    }

    /**
     * 从圈移除用户（立即清除缓存）
     */
    public void removeUserFromCircle(Long userId, String circleId) {
        String key = USER_CIRCLES_KEY + userId;
        redisTemplate.opsForSet().remove(key, circleId);

        // 清除圈成员缓存
        String circleKey = CIRCLE_MEMBERS_KEY + circleId;
        redisTemplate.delete(circleKey);
    }

    // ============================================================
    // 圈成员列表缓存
    // ============================================================

    /**
     * 获取圈成员列表（缓存）
     */
    public Set<Object> getCircleMembers(String circleId) {
        String key = CIRCLE_MEMBERS_KEY + circleId;
        return redisTemplate.opsForSet().members(key);
    }

    /**
     * 批量重置圈成员缓存
     */
    public void resetCircleMemberCache(String... circleIds) {
        for (String circleId : circleIds) {
            redisTemplate.delete(CIRCLE_MEMBERS_KEY + circleId);
        }
    }

    // ============================================================
    // 房间/帖子圈归属缓存
    // ============================================================

    /**
     * 缓存房间圈归属
     */
    public void cacheRoomCircle(String roomId, String circleId) {
        redisTemplate.opsForValue().set(
            ROOM_CIRCLE_KEY + roomId, circleId,
            Duration.ofSeconds(DEFAULT_TTL * 2));
    }

    /**
     * 缓存帖子圈归属
     */
    public void cachePostCircle(String postId, String circleId) {
        redisTemplate.opsForValue().set(
            POST_CIRCLE_KEY + postId, circleId,
            Duration.ofSeconds(DEFAULT_TTL * 2));
    }

    /**
     * 清除指定内容类型的圈缓存
     */
    public void clearContentCache(String type, String contentId) {
        String key = ("room".equals(type) ? ROOM_CIRCLE_KEY : POST_CIRCLE_KEY) + contentId;
        redisTemplate.delete(key);
    }

    // ============================================================
    // 集群缓存失效广播
    // ============================================================

    /**
     * 发布缓存失效事件（集群同步）
     */
    public void publishInvalidation(Long userId, String circleId, String action) {
        Map<String, Object> message = Map.of(
            "userId", userId != null ? userId.toString() : "",
            "circleId", circleId != null ? circleId : "",
            "action", action,
            "timestamp", System.currentTimeMillis()
        );
        redisTemplate.convertAndSend("circle:invalidate", message);
    }

    /**
     * 批量清除用户相关所有缓存
     */
    public void clearAllUserCaches(Long userId) {
        List<String> keys = List.of(
            USER_CIRCLES_KEY + userId
        );
        redisTemplate.delete(keys);
    }
}
