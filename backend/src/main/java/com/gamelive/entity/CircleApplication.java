package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import java.time.LocalDateTime;

/**
 * 圈加入申请实体
 */
@Entity
@Table(name = "circle_applications",
    indexes = {
        @Index(name = "idx_app_circle", columnList = "circleId, status"),
        @Index(name = "idx_app_user",   columnList = "applicantId")
    })
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CircleApplication {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String applicationId;

    @Column(nullable = false, length = 64)
    private String circleId;

    @Column(nullable = false)
    private Long applicantId;

    @Column(length = 200)
    private String message;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    private ApplicationStatus status = ApplicationStatus.PENDING;

    private Long reviewedBy;
    private LocalDateTime reviewTime;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum ApplicationStatus {
        PENDING,
        APPROVED,
        REJECTED
    }
}
