package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.*;
import java.time.LocalDateTime;

/**
 * 圈流动事件实体
 */
@Entity
@Table(name = "circle_flow_events")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CircleFlowEvent {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String eventId;

    @Column(nullable = false, length = 30)
    private String eventType;

    @Column(length = 64)
    private String sourceCircleId;

    @Column(length = 64)
    private String targetCircleId;

    /** 操作人 */
    private Long operatorId;

    /** 事件描述 */
    @Column(length = 500)
    private String description;

    @Column(nullable = false, length = 20)
    @Builder.Default
    private String status = "SUCCESS";

    @Column(nullable = false)
    private LocalDateTime eventTime;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
        if (eventTime == null) eventTime = LocalDateTime.now();
    }
}
