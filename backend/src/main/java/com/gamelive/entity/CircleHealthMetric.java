package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 圈健康度指标实体
 */
@Entity
@Table(name = "circle_health_metrics",
    uniqueConstraints = @UniqueConstraint(columnNames = {"circleId", "metricDate"}))
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CircleHealthMetric {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 64)
    private String circleId;

    @Column(nullable = false)
    private LocalDate metricDate;

    @Column(nullable = false)
    @Builder.Default
    private Integer totalMembers = 0;

    @Column(nullable = false)
    @Builder.Default
    private Integer activeMembers7d = 0;

    @Column(nullable = false)
    @Builder.Default
    private Integer newPosts7d = 0;

    @Column(nullable = false)
    @Builder.Default
    private Integer newComments7d = 0;

    @Column(nullable = false)
    @Builder.Default
    private Integer newJoins7d = 0;

    @Column(nullable = false)
    @Builder.Default
    private Integer leftMembers7d = 0;

    @Column(nullable = false, precision = 5, scale = 4)
    @Builder.Default
    private BigDecimal churnRate7d = BigDecimal.ZERO;

    @Column(nullable = false)
    @Builder.Default
    private Integer healthScore = 100;

    @Column(nullable = false, length = 20)
    @Builder.Default
    private String healthLevel = "HEALTHY";

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }
}
