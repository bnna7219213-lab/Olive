package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "users")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class User {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String username;

    @Column(unique = true, nullable = false, length = 128)
    private String email;

    @Column(nullable = false)
    private String password;

    @Column(length = 64)
    private String nickname;

    @Column(length = 255)
    private String avatar;

    @Column(nullable = false)
    @Builder.Default
    private Long coins = 1000L;  // 金币余额，默认1000

    @Column(nullable = false)
    @Builder.Default
    private Long diamonds = 0L;  // 钻石数量

    @Column(nullable = false)
    @Builder.Default
    private Integer level = 1;   // 用户等级

    @Column(nullable = false)
    @Builder.Default
    private Long totalGiftValue = 0L;  // 累计送出礼物价值

    @Column(nullable = false)
    @Builder.Default
    private Long earnedGiftValue = 0L; // 累计收到礼物价值

    @Column(nullable = false)
    @Builder.Default
    private Integer experience = 0;    // 经验值

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private UserRole role = UserRole.USER;

    @Column(nullable = false)
    @Builder.Default
    private Boolean isActive = true;

    private LocalDateTime lastLoginTime;

    // ============================================================
    // 圈层字段（V5 迁移追加）
    // ============================================================

    /** 主圈 ID（用户的默认归属圈，可为 null） */
    @Column(length = 64)
    private String primaryCircleId;

    /**
     * 全局可见性（NORMAL/GLOBAL/ISOLATED）
     * 对应 {@link com.gamelive.circle.UserVisibility}
     */
    @Column(nullable = false, length = 20)
    @Builder.Default
    private String circleVisibility = "NORMAL";

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @Column(nullable = false)
    private LocalDateTime updateTime;

    /** 性别 */
    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    private Gender gender;

    // ============================================================
    // 地区字段（注册必填，后续不可更改）
    // ============================================================

    @Column(length = 64)
    private String regionCountry;  // 国家

    @Column(length = 64)
    private String regionProvince; // 省/直辖市/自治区

    @Column(length = 64)
    private String regionCity;     // 市

    @Column(length = 64)
    private String regionDistrict; // 区/镇/乡/村

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
        updateTime = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        updateTime = LocalDateTime.now();
    }

    public enum UserRole {
        USER,      // 普通用户
        ANCHOR,    // 主播
        ADMIN,     // 管理员
        VIP        // VIP用户
    }

    public enum Gender {
        MALE,        // 男
        FEMALE,      // 女
        OTHER,       // 其他
        PREFER_NOT_TO_SAY  // 不愿透露
    }
}
