package com.gamelive.service;

import com.gamelive.circle.CircleContext;
import com.gamelive.circle.UserVisibility;
import com.gamelive.entity.ForumPost;
import com.gamelive.entity.Room;
import com.gamelive.entity.User;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.ForumPostRepository;
import com.gamelive.repository.RoomRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisCallback;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 圈层可见性服务
 * 提供圈层三级拦截的辅助方法与内容圈归属查询
 *
 * <p>P0-1 修复：</p>
 * <ul>
 *   <li>canViewCircleFull / isInvisible / isMasked 原先直接 {@code CircleContext.get().getVisibility()}，
 *       未登录请求（匿名）下 {@code get()} 返回 null → NPE。现改为使用 null 安全的便捷方法。</li>
 *   <li>getRoomCircle / getPostCircle / getRoomVisibilityLevel / getPostVisibility 原先是
 *       空实现或硬编码 "CIRCLE_ONLY"，导致 ShareController 永远走"公开内容"分支。现接入真实仓储。</li>
 *   <li>batchGetUserCircles 原先把一个本地私有 {@code RedisCallback} 接口强转后传给
 *       {@code redisTemplate.executePipelined}，与 Spring 的 RedisCallback 类型不匹配，
 *       属于编译错误。已改用 Spring 的 RedisCallback。</li>
 * </ul>
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleVisibilityService {

    private static final String ROOM_CIRCLE_KEY = "room:circle:";
    private static final String POST_CIRCLE_KEY = "post:circle:";
    private static final long CACHE_TTL = 600L;

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final RoomRepository roomRepository;
    private final ForumPostRepository postRepository;
    private final UserRepository userRepository;
    private final RedisTemplate<String, Object> redisTemplate;

    // ============================================================
    // 可见性判定方法（null 安全：匿名请求不会 NPE）
    // ============================================================

    /**
     * 当前用户能否完整查看指定圈的内容
     */
    public boolean canViewCircleFull(String circleId) {
        if (circleId == null) return true;
        if (CircleContext.isGlobal()) return true;
        if (CircleContext.isIsolated()) return false;
        return CircleContext.isInCircle(circleId);
    }

    /**
     * 指定内容在当前用户视角是否完全不可见（第一级拦截）
     */
    public boolean isInvisible(String circleId, String visibilityLevel) {
        if (circleId == null || "PUBLIC".equals(visibilityLevel)) return false;
        if (CircleContext.isGlobal()) return false;
        if (CircleContext.isIsolated()) return true;
        return "CIRCLE_ONLY".equals(visibilityLevel) && !CircleContext.isInCircle(circleId);
    }

    /**
     * 指定内容在当前用户视角是否遮罩可见（第二级拦截）
     */
    public boolean isMasked(String circleId, String visibilityLevel) {
        if (circleId == null || "PUBLIC".equals(visibilityLevel)) return false;
        if (CircleContext.isGlobal()) return false;
        if (CircleContext.isIsolated()) return false;
        return "CIRCLE_MASK".equals(visibilityLevel) && !CircleContext.isInCircle(circleId);
    }

    // ============================================================
    // 内容圈归属查询（P0-1：接入真实仓储，不再返回空实现）
    // ============================================================

    /**
     * 获取房间所属圈
     *
     * @return 圈 ID；房间不存在、公开房间或 circleId 为空时返回 null
     */
    public String getRoomCircle(String roomId) {
        if (roomId == null || roomId.isEmpty()) return null;

        String cacheKey = ROOM_CIRCLE_KEY + roomId;
        Object cached = redisTemplate.opsForValue().get(cacheKey);
        if (cached != null) return cached.toString();

        Room room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room == null) return null;

        String circleId = room.getCircleId();
        if (circleId != null) {
            redisTemplate.opsForValue().set(cacheKey, circleId, Duration.ofSeconds(CACHE_TTL));
        }
        return circleId;
    }

    /**
     * 获取帖子所属圈
     */
    public String getPostCircle(String postId) {
        if (postId == null || postId.isEmpty()) return null;

        String cacheKey = POST_CIRCLE_KEY + postId;
        Object cached = redisTemplate.opsForValue().get(cacheKey);
        if (cached != null) return cached.toString();

        ForumPost post = findPostById(postId);
        if (post == null) return null;

        String circleId = post.getCircleId();
        if (circleId != null) {
            redisTemplate.opsForValue().set(cacheKey, circleId, Duration.ofSeconds(CACHE_TTL));
        }
        return circleId;
    }

    /**
     * 获取房间可见性级别
     *
     * <p>房间不存在时返回 PUBLIC（分享链接打不开，由调用方处理），
     * 不再硬编码 CIRCLE_ONLY 把公开房间误判成圈内可见。</p>
     */
    public String getRoomVisibilityLevel(String roomId) {
        if (roomId == null || roomId.isEmpty()) return "PUBLIC";
        Room room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room == null || room.getVisibilityLevel() == null) return "PUBLIC";
        return room.getVisibilityLevel();
    }

    /**
     * 获取帖子可见性级别
     */
    public String getPostVisibility(String postId) {
        if (postId == null || postId.isEmpty()) return "PUBLIC";
        ForumPost post = findPostById(postId);
        if (post == null || post.getVisibility() == null) return "PUBLIC";
        return post.getVisibility();
    }

    /**
     * 按字符串 ID 解析帖子（分享链接里的 ID 是字符串，实体主键是 Long）
     */
    private ForumPost findPostById(String postId) {
        try {
            Long id = Long.valueOf(postId.trim());
            return postRepository.findById(id).orElse(null);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    // ============================================================
    // 不依赖 ThreadLocal 的判定（WebSocket / STOMP 路径专用）
    // ============================================================

    /**
     * 数据库直查判定用户可否访问指定房间。
     *
     * <p><b>为什么需要这个：</b>{@link com.gamelive.circle.CircleInterceptor} 只覆盖
     * {@code /api/rooms}、{@code /api/forum}、{@code /api/circles} 的 REST 请求。
     * WebSocket/STOMP 的 {@code @MessageMapping} 处理器不在 Servlet 拦截链上，
     * {@code CircleContext} 恒为 null，按匿名处理会把圈内用户一起挡掉。
     * 这个方法绕开线程上下文直接查库，供实时通道复用同一套圈层口径。</p>
     *
     * @return "OK" 可访问；"INVISIBLE" 第一级拦截（应伪装成不存在）；
     *         "CIRCLE_RESTRICTED" 第二级拦截（可感知不可访问）
     */
    public String accessLevelFor(Room room, Long userId) {
        if (room == null || userId == null) return "INVISIBLE";

        String circleId = room.getCircleId();
        String visibility = room.getVisibilityLevel();
        if (circleId == null || "PUBLIC".equals(visibility)) return "OK";

        User user = userRepository.findById(userId).orElse(null);
        if (user == null) return "INVISIBLE";

        // 房主始终可访问自己的房间
        if (room.getAnchor() != null && userId.equals(room.getAnchor().getId())) return "OK";
        // 平台管理员与被授予全局可见性的用户
        if (user.getRole() == User.UserRole.ADMIN) return "OK";
        if (UserVisibility.GLOBAL.name().equals(user.getCircleVisibility())) return "OK";

        boolean inCircle = circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, userId);
        if (inCircle) return "OK";

        return "CIRCLE_ONLY".equals(visibility) ? "INVISIBLE" : "CIRCLE_RESTRICTED";
    }

    // ============================================================
    // 批量圈归属查询（Redis Pipeline 优化）
    // ============================================================

    /**
     * 批量查询用户的圈归属
     *
     * <p>注意：Redis value 存的是 byte[]，必须逐元素转字符串，
     * 不能直接对 byte[] 调 toString()（会得到 [B@hash 而不是圈 ID）。</p>
     */
    @Transactional(readOnly = true)
    public Map<Long, Set<String>> batchGetUserCircles(Set<Long> userIds) {
        if (userIds.isEmpty()) return Collections.emptyMap();

        byte[][] keys = userIds.stream()
                .map(id -> ("user:circles:" + id).getBytes())
                .toArray(byte[][]::new);

        List<Object> results = redisTemplate.executePipelined((RedisCallback<Object>) connection -> {
            for (byte[] key : keys) {
                connection.sMembers(key);
            }
            return null;
        });

        Map<Long, Set<String>> map = new HashMap<>();
        Iterator<Long> idIter = userIds.iterator();
        for (Object result : results) {
            if (!idIter.hasNext()) break;
            Long userId = idIter.next();

            Set<String> circles = new LinkedHashSet<>();
            if (result instanceof Collection<?> members) {
                for (Object member : members) {
                    circles.add(member instanceof byte[] bytes
                            ? new String(bytes)
                            : String.valueOf(member));
                }
            }
            map.put(userId, circles);
        }
        return map;
    }

    // ============================================================
    // 评论圈投影过滤
    // ============================================================

    /**
     * 过滤当前用户可见的评论列表（圈投影）
     */
    public <T> List<T> filterVisibleComments(
            List<T> comments,
            CommentAccessor<T> accessor) {

        Long currentUserId = CircleContext.getUserId();
        Set<String> myCircles = CircleContext.getMyCircles();
        // 匿名/未初始化上下文按 NORMAL 处理：受圈层规则约束，看不到任何圈内容
        UserVisibility vis = CircleContext.get() != null
                ? CircleContext.get().getVisibility()
                : UserVisibility.NORMAL;

        if (vis == UserVisibility.GLOBAL) {
            return new ArrayList<>(comments); // 超管可见所有
        }

        List<T> result = new ArrayList<>();
        for (T comment : comments) {
            Long authorId = accessor.getAuthorId(comment);
            Set<String> authorCircles = accessor.getAuthorCircles(comment);
            boolean isAuthorComment = accessor.isAuthorComment(comment);

            // 帖子作者的评论始终可见
            if (isAuthorComment) {
                result.add(comment);
                continue;
            }

            // 自己的评论始终可见
            if (authorId != null && currentUserId != null && authorId.equals(currentUserId)) {
                result.add(comment);
                continue;
            }

            // 共同圈检查
            boolean hasCommon = myCircles.stream().anyMatch(authorCircles::contains);
            if (hasCommon) {
                result.add(comment);
            }
            // 无共同圈 → 跳过（这条评论对当前用户不存在）
        }
        return result;
    }

    /**
     * 评论访问器接口（用于过滤评论时的字段访问）
     */
    public interface CommentAccessor<T> {
        Long getAuthorId(T comment);
        Set<String> getAuthorCircles(T comment);
        boolean isAuthorComment(T comment);
    }
}
