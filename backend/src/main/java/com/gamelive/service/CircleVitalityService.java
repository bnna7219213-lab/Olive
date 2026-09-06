package com.gamelive.service;

import com.gamelive.circle.CircleContext;
import com.gamelive.entity.Circle;
import com.gamelive.repository.CircleHealthMetricRepository;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

/**
 * 圈生命力维护服务
 *
 * 每日健康检查 + 自动注入新鲜血液 + 衰退圈处理
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleVitalityService {

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final CircleHealthMetricRepository healthMetricRepo;
    private final CircleHealthService healthService;
    private final CircleRecommendationService recommendationService;

    // ============================================================
    // 每日健康检查（凌晨3点执行）
    // ============================================================

    @Scheduled(cron = "0 0 3 * * ?")
    public void dailyHealthCheck() {
        log.info("开始每日圈健康检查...");
        List<Circle> allCircles = circleRepo.findByIsActiveTrue();

        for (Circle circle : allCircles) {
            try {
                var metric = healthService.calculateHealthMetrics(circle.getCircleId());
                if (metric == null) continue;

                int score = metric.getHealthScore();
                String level = metric.getHealthLevel();

                switch (level) {
                    case "THRIVING":
                    case "HEALTHY":
                        // 健康，轻度推荐
                        recommendationService.recommendByTags(
                            circle, RecommendLevel.LOW);
                        break;

                    case "DECLINING":
                        // 衰退，主动推荐
                        log.warn("圈 {} 进入衰退期 (score={})", circle.getCircleId(), score);
                        recommendationService.recommendByTags(
                            circle, RecommendLevel.MEDIUM);
                        break;

                    case "CRITICAL":
                        // 危险，强力干预
                        log.warn("圈 {} 处于危险期 (score={})", circle.getCircleId(), score);
                        recommendationService.recommendByTags(
                            circle, RecommendLevel.HIGH);
                        break;

                    case "DEAD":
                        // 已死
                        log.warn("圈 {} 已死亡 (score={})", circle.getCircleId(), score);
                        handleDeadCircle(circle);
                        break;
                }
            } catch (Exception e) {
                log.error("检查圈 {} 健康度失败: {}", circle.getCircleId(), e.getMessage());
            }
        }
    }

    /**
     * 向衰退圈注入推荐
     */
    @Transactional
    public void injectRecommendations(String circleId, int count) {
        Circle circle = circleRepo.findByCircleIdAndIsActiveTrue(circleId)
            .orElseThrow(() -> new RuntimeException("圈不存在"));

        // 获取标签匹配的用户
        String[] tags = parseTags(circle.getTags());
        if (tags.length == 0) return;

        // 查找不在该圈内的、标签匹配的用户
        Set<Long> existingMembers = circleMemberRepo.findActiveUserIdsByCircleId(circleId);
        List<Long> candidates = circleRepo.findUsersByTagsNotInCircle(tags, circleId, count);

        for (Long userId : candidates) {
            if (!existingMembers.contains(userId)) {
                log.info("向圈 {} 推荐注入用户 {}", circleId, userId);
                // 实际推送推荐通知的逻辑
            }
        }
    }

    /**
     * 处理已死亡的圈
     */
    private void handleDeadCircle(Circle circle) {
        // 查找同类型中最健康的圈
        String[] tags = parseTags(circle.getTags());
        if (tags.length > 0) {
            List<Circle> healthyOnes = circleRepo.findHealthiestByTags(tags, 1);
            if (!healthyOnes.isEmpty()) {
                Circle bestTarget = healthyOnes.get(0);
                if (bestTarget != null && !bestTarget.getCircleId().equals(circle.getCircleId())) {
                    log.info("建议将死亡圈 {} 合并到 {}",
                        circle.getCircleId(), bestTarget.getCircleId());
                    // 通知圈主合并
                }
            }
        }
    }

    private String[] parseTags(String tagsJson) {
        if (tagsJson == null || tagsJson.isBlank()) return new String[0];
        return tagsJson.replace("[", "").replace("]", "")
            .replace("\"", "").split(",");
    }

    /**
     * 推荐级别
     */
    public enum RecommendLevel {
        LOW(5), MEDIUM(15), HIGH(30);
        final int count;
        RecommendLevel(int count) { this.count = count; }
    }
}
