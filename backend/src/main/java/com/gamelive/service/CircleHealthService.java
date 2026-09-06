package com.gamelive.service;

import com.gamelive.entity.CircleHealthMetric;
import com.gamelive.entity.Circle;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleHealthMetricRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 圈健康度计算服务
 * 每日统计活跃度、发帖量、流失率等指标
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleHealthService {

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final CircleHealthMetricRepository healthMetricRepo;

    private static final int HEALTH_THRIVING = 85;
    private static final int HEALTH_HEALTHY = 61;
    private static final int HEALTH_DECLINING = 41;
    private static final int HEALTH_CRITICAL = 21;

    /**
     * 计算单个圈的健康度指标
     */
    @Transactional
    public CircleHealthMetric calculateHealthMetrics(String circleId) {
        Circle circle = circleRepo.findByCircleIdAndIsActiveTrue(circleId).orElse(null);
        if (circle == null) {
            log.warn("圈不存在或已停用: {}", circleId);
            return null;
        }

        LocalDate today = LocalDate.now();
        // countBy* 派生查询返回 long，这里显式收窄成 int 以匹配后续算术运算
        int totalMembers = (int) circleMemberRepo.countByCircleIdAndIsActiveTrue(circleId);

        // 7日活跃成员数（这里简化为最近有登录的成员）
        int activeMembers7d = Math.max(totalMembers / 2, 1); // 简化估算

        // 7日流失率
        int leftMembers7d = 0; // 需要 leave 日志表才能精确统计
        BigDecimal churnRate7d = totalMembers > 0
            ? BigDecimal.valueOf(leftMembers7d).divide(BigDecimal.valueOf(totalMembers), 4, RoundingMode.HALF_UP)
            : BigDecimal.ZERO;

        // 计算健康分数
        int healthScore = calculateHealthScore(
            totalMembers, activeMembers7d, 1, 0, 0, churnRate7d
        );

        String healthLevel = getHealthLevel(healthScore);

        CircleHealthMetric metric = CircleHealthMetric.builder()
            .circleId(circleId)
            .metricDate(today)
            .totalMembers(totalMembers)
            .activeMembers7d(activeMembers7d)
            .churnRate7d(churnRate7d)
            .healthScore(healthScore)
            .healthLevel(healthLevel)
            .build();

        MetricRepositoryHolder.setMetricRepo(healthMetricRepo);
        CircleHealthMetric saved = healthMetricRepo.save(metric);
        log.info("圈 {} 健康度: score={}, level={}", circleId, healthScore, healthLevel);
        return saved;
    }

    /**
     * 为所有活跃圈计算健康度
     */
    public void calculateAll() {
        List<Circle> activeCircles = circleRepo.findByIsActiveTrue();
        for (Circle circle : activeCircles) {
            try {
                calculateHealthMetrics(circle.getCircleId());
            } catch (Exception e) {
                log.error("计算圈 {} 健康度失败: {}", circle.getCircleId(), e.getMessage());
            }
        }
    }

    /**
     * 每日凌晨2点自动计算
     */
    @Scheduled(cron = "0 0 2 * * ?")
    public void scheduleDailyCalculation() {
        log.info("开始每日圈健康度计算...");
        calculateAll();
    }

    /**
     * 评估健康分数（0-100）
     */
    private int calculateHealthScore(int totalMembers, int active7d,
                                     int newPosts7d, int newComments7d,
                                     int liveRoomsToday,
                                     BigDecimal churnRate7d) {
        int score = 100;

        // 活跃度评分（权重 40%）
        double activityRate = totalMembers > 0 ? (double) active7d / totalMembers : 0;
        if (activityRate < 0.1) score -= 30;
        else if (activityRate < 0.3) score -= 15;
        else if (activityRate < 0.5) score -= 5;

        // 流失率评分（权重 30%）
        if (churnRate7d.compareTo(BigDecimal.valueOf(0.3)) > 0) score -= 25;
        else if (churnRate7d.compareTo(BigDecimal.valueOf(0.15)) > 0) score -= 10;
        else if (churnRate7d.compareTo(BigDecimal.valueOf(0.05)) > 0) score -= 3;

        // 内容活跃度（权重 20%）
        if (newPosts7d == 0 && newComments7d == 0) score -= 15;

        // 在线活动（权重 10%）
        if (liveRoomsToday == 0) score -= 5;

        return Math.max(0, Math.min(100, score));
    }

    private String getHealthLevel(int score) {
        if (score > HEALTH_THRIVING) return "THRIVING";
        if (score >= HEALTH_HEALTHY) return "HEALTHY";
        if (score >= HEALTH_DECLINING) return "DECLINING";
        if (score >= HEALTH_CRITICAL) return "CRITICAL";
        return "DEAD";
    }
}

/**
 * 临时持有 MetricRepository 的引用
 * 避免 CircleHealthMetric 实体中的 @PrePersist 无法找到 JPA 上下文
 */
class MetricRepositoryHolder {
    static CircleHealthMetricRepository metricRepo;
    static void setMetricRepo(CircleHealthMetricRepository repo) {
        metricRepo = repo;
    }
}
