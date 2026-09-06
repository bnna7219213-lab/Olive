package com.gamelive.service;

import com.gamelive.entity.Circle;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.util.*;
import java.util.stream.Collectors;

/**
 * 圈推荐服务
 * 基于标签匹配、社交关系和健康度综合推荐
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleRecommendationService {

    private static final int DEFAULT_LIMIT = 10;

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final UserRepository userRepo;
    private final JdbcTemplate jdbcTemplate;

    /**
     * 为用户推荐圈
     */
    public List<Circle> recommendCircles(Long userId, int limit) {
        if (limit <= 0) limit = DEFAULT_LIMIT;

        Set<String> alreadyJoined = circleMemberRepo.findActiveCircleIdsByUserId(userId);
        Set<String> resultCircleIds = new LinkedHashSet<>();

        // 1. 标签匹配推荐（最高优先级）
        List<Circle> tagMatched = recommendByTags(userId, alreadyJoined);
        for (Circle c : tagMatched) {
            if (resultCircleIds.size() >= limit) break;
            resultCircleIds.add(c.getCircleId());
        }

        // 2. 社交推荐（好友所在的圈）
        if (resultCircleIds.size() < limit) {
            List<Circle> social = recommendBySocial(userId, alreadyJoined, resultCircleIds);
            for (Circle c : social) {
                if (resultCircleIds.size() >= limit) break;
                resultCircleIds.add(c.getCircleId());
            }
        }

        // 3. 健康度推荐（补充，保证推荐数）
        if (resultCircleIds.size() < limit) {
            List<Circle> healthiest = recommendByHealth(alreadyJoined, resultCircleIds, limit - resultCircleIds.size());
            for (Circle c : healthiest) {
                if (resultCircleIds.size() >= limit) break;
                resultCircleIds.add(c.getCircleId());
            }
        }

        return resultCircleIds.stream()
            .map(id -> circleRepo.findByCircleIdAndIsActiveTrue(id).orElse(null))
            .filter(Objects::nonNull)
            .collect(Collectors.toList());
    }

    /**
     * 基于标签匹配推荐
     */
    private List<Circle> recommendByTags(Long userId, Set<String> alreadyJoined) {
        // 获取用户标签
        String[] userTags = getUserTags(userId);
        if (userTags.length == 0) return Collections.emptyList();

        // 查找标签匹配度最高的圈
        return circleRepo.findHealthiestByTags(userTags, 5);
    }

    /**
     * 基于社交关系推荐（好友所在的圈）
     */
    private List<Circle> recommendBySocial(Long userId, Set<String> alreadyJoined, Set<String> excluded) {
        // 查找用户好友（也使用 circle_members 判断 - 有共同圈的用户是潜在好友）
        Set<Long> friendIds = circleRepo.findFriendUserIds(userId, 50);
        if (friendIds.isEmpty()) return Collections.emptyList();

        // 收集好友所在的圈（排除已加入的和已推荐的）
        Set<String> recommended = new LinkedHashSet<>();
        for (Long friendId : friendIds) {
            Set<String> friendCircles = circleMemberRepo.findActiveCircleIdsByUserId(friendId);
            for (String cid : friendCircles) {
                if (!alreadyJoined.contains(cid) && !excluded.contains(cid)) {
                    recommended.add(cid);
                }
            }
        }

        // 按成员数排序（热门优先）
        return recommended.stream()
            .map(id -> circleRepo.findByCircleIdAndIsActiveTrue(id).orElse(null))
            .filter(Objects::nonNull)
            .sorted((a, b) -> Long.compare(
                circleMemberRepo.countByCircleIdAndIsActiveTrue(b.getCircleId()),
                circleMemberRepo.countByCircleIdAndIsActiveTrue(a.getCircleId())
            ))
            .limit(5)
            .collect(Collectors.toList());
    }

    /**
     * 基于健康度推荐（系统推荐）
     */
    private List<Circle> recommendByHealth(Set<String> alreadyJoined, Set<String> excluded, int limit) {
        return circleRepo.findHealthiestByTags(new String[]{}, limit);
    }

    /**
     * 获取用户标签
     *
     * 用户兴趣标签存在 V7 迁移建的 user_interest_tags 表中，User 实体上没有 tags 字段
     * （原实现调用 user.getTags() 属历史编译错误）。这里直接查表。
     * 该表依赖 Flyway 迁移执行；若迁移未跑则表不存在，降级返回空数组，
     * 推荐流程退回健康度推荐，不抛异常阻断整个接口。
     */
    private String[] getUserTags(Long userId) {
        try {
            List<String> tags = jdbcTemplate.queryForList(
                    "SELECT tag FROM user_interest_tags WHERE user_id = ?",
                    String.class, userId);
            return tags.toArray(new String[0]);
        } catch (Exception e) {
            log.warn("查询用户兴趣标签失败（表可能尚未由迁移创建）: userId={}, err={}", userId, e.getMessage());
            return new String[0];
        }
    }

    // ============================================================
    // 供 CircleVitalityService 调用的推荐方法
    // ============================================================

    /**
     * 向指定圈推荐新用户（按级别）
     */
    public void recommendByTags(Circle circle, CircleVitalityService.RecommendLevel level) {
        String[] tags = parseTags(circle.getTags());
        if (tags.length == 0) return;

        int targetCount = level.count;
        Set<Long> existingMembers = circleMemberRepo.findActiveUserIdsByCircleId(circle.getCircleId());

        // 查找标签匹配的用户
        List<Long> candidates = circleRepo.findUsersByTagsNotInCircle(tags, circle.getCircleId(), targetCount);
        for (Long userId : candidates) {
            if (!existingMembers.contains(userId)) {
                log.info("推荐用户 {} 加入圈 {} (等级: {})", userId, circle.getCircleId(), level);
            }
        }
    }

    private String[] parseTags(String tagsJson) {
        if (tagsJson == null || tagsJson.isBlank()) return new String[0];
        return tagsJson.replace("[", "").replace("]", "")
            .replace("\"", "").split(",");
    }
}
