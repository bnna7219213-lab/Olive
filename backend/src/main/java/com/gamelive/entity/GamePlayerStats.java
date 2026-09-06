package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "game_player_stats")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GamePlayerStats {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "session_id", nullable = false)
    private GameSession session;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Column(nullable = false)
    @Builder.Default
    private Integer kills = 0;  // 击杀数

    @Column(nullable = false)
    @Builder.Default
    private Integer deaths = 0;  // 死亡数

    @Column(nullable = false)
    @Builder.Default
    private Integer assists = 0;  // 助攻数

    @Column(nullable = false)
    @Builder.Default
    private Integer score = 0;  // 得分

    @Column(nullable = false)
    @Builder.Default
    private Integer damage = 0;  // 造成伤害

    @Column(nullable = false)
    @Builder.Default
    private Integer healing = 0;  // 治疗量

    @Column(nullable = false)
    @Builder.Default
    private Integer playTime = 0;  // 参与时长（秒）

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private GameResult result = GameResult.LOST;

    @Column(length = 100)
    private String mvpReason;  // MVP理由

    @Column(nullable = false)
    @Builder.Default
    private Integer experienceEarned = 0;  // 获得经验

    @Column(nullable = false)
    @Builder.Default
    private Long coinsEarned = 0L;  // 获得金币

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum GameResult {
        WIN,    // 胜利
        LOST,   // 失败
        DRAW    // 平局
    }
}
