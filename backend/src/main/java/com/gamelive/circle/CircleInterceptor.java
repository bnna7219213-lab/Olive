package com.gamelive.circle;

import com.gamelive.entity.User;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.UserRepository;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.time.Duration;
import java.util.Collections;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 圈层请求拦截器
 *
 * <p>在 {@code preHandle} 阶段从 Redis/DB 加载当前用户的圈归属信息，
 * 写入 {@link CircleContext}（ThreadLocal）。</p>
 *
 * <p>拦截路径由 {@link CircleWebConfig} 配置，仅对涉圈接口生效：</p>
 * <ul>
 *   <li>/api/rooms/**</li>
 *   <li>/api/forum/**</li>
 *   <li>/api/circles/**</li>
 * </ul>
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class CircleInterceptor implements HandlerInterceptor {

    private static final String REDIS_KEY_PREFIX = "user:circles:";
    private static final long   CACHE_TTL_SECONDS = 300L;

    private final RedisTemplate<String, Object> redisTemplate;
    private final CircleMemberRepository        circleMemberRepo;
    private final UserRepository                userRepository;

    @Override
    public boolean preHandle(HttpServletRequest request,
                             HttpServletResponse response,
                             Object handler) {

        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !auth.isAuthenticated()
                || "anonymousUser".equals(auth.getPrincipal())) {
            // 未登录的公开接口放行，CircleContext 保持空
            return true;
        }

        String username = auth.getName();

        // 从 DB 获取用户信息
        User user = userRepository.findByUsername(username).orElse(null);
        if (user == null) {
            return true;
        }

        Long userId = user.getId();

        // 1. 优先从 Redis 读取用户圈列表
        String cacheKey = REDIS_KEY_PREFIX + userId;
        Set<Object> cached = redisTemplate.opsForSet().members(cacheKey);

        Set<String> circleIds;
        if (cached != null && !cached.isEmpty()) {
            circleIds = cached.stream()
                .map(Object::toString)
                .collect(Collectors.toSet());
        } else {
            // 2. Redis 未命中，从数据库查询
            circleIds = circleMemberRepo.findActiveCircleIdsByUserId(userId);

            // 3. 写入 Redis 缓存
            if (!circleIds.isEmpty()) {
                redisTemplate.opsForSet().add(cacheKey, circleIds.toArray());
                redisTemplate.expire(cacheKey, Duration.ofSeconds(CACHE_TTL_SECONDS));
            } else {
                circleIds = Collections.emptySet();
            }
        }

        // 4. 解析用户全局可见性
        UserVisibility visibility = resolveVisibility(user);

        // 5. 写入线程上下文
        CircleContext.set(new CircleInfo(userId, circleIds, visibility));

        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request,
                                HttpServletResponse response,
                                Object handler, Exception ex) {
        // 请求结束，清理 ThreadLocal 防止内存泄漏
        CircleContext.clear();
    }

    // ============================================================
    // 私有方法
    // ============================================================

    private UserVisibility resolveVisibility(User user) {
        // User.circleVisibility 字段映射
        String rawVis = user.getCircleVisibility();
        if (rawVis == null) return UserVisibility.NORMAL;
        try {
            return UserVisibility.valueOf(rawVis);
        } catch (IllegalArgumentException e) {
            return UserVisibility.NORMAL;
        }
    }
}
