package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "gifts")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class Gift {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String giftId;  // 礼物唯一标识

    @Column(nullable = false, length = 64)
    private String name;  // 礼物名称

    @Column(nullable = false)
    private Integer price;  // 价格（金币）

    @Column(nullable = false)
    @Builder.Default
    private Integer diamonds = 0;  // 对应钻石价值

    @Column(length = 255)
    private String icon;  // 礼物图标URL

    @Column(length = 500)
    private String animationUrl;  // 动画效果URL

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private GiftType type = GiftType.NORMAL;

    @Column(nullable = false)
    @Builder.Default
    private Boolean isActive = true;  // 是否上架

    @Column(nullable = false)
    @Builder.Default
    private Integer sortOrder = 0;  // 排序

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum GiftType {
        NORMAL,   // 普通礼物
        PREMIUM,  // 豪华礼物
        SPECIAL,  // 特效礼物
        LIMITED   // 限定礼物
    }
}
