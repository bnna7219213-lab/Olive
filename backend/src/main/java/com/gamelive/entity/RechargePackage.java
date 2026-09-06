package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "recharge_packages")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RechargePackage {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 32)
    private String packageId;  // 套餐ID

    @Column(nullable = false, length = 64)
    private String name;  // 套餐名称

    @Column(nullable = false)
    private Long price;  // 价格（分）

    @Column(nullable = false)
    private Long coins;  // 金币数量

    @Column(nullable = false)
    @Builder.Default
    private Long bonusCoins = 0L;  // 赠送金币

    @Column(nullable = false)
    @Builder.Default
    private Boolean isLimited = false;  // 是否限时

    @Column
    private LocalDateTime startTime;  // 限时开始时间

    @Column
    private LocalDateTime endTime;  // 限时结束时间

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private PackageStatus status = PackageStatus.ACTIVE;

    @Column(nullable = false)
    @Builder.Default
    private Integer sortOrder = 0;  // 排序

    @Column(nullable = false)
    @Builder.Default
    private Boolean isDefault = false;  // 是否为默认选中

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum PackageStatus {
        ACTIVE,    // 上架
        INACTIVE,  // 下架
        DELETED    // 已删除
    }
}
