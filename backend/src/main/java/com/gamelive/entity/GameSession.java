package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "game_sessions")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GameSession {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false, length = 64)
    private String sessionId;  // 场次唯一标识

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id", nullable = false)
    private Room room;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private GameType gameType;

    @Column(nullable = false)
    @Builder.Default
    private Integer duration = 0;  // 游戏时长（秒）

    @Column(nullable = false)
    @Builder.Default
    private Integer participantCount = 0;  // 参与人数

    @Column(length = 500)
    private String audioFileUrl;  // 录音文件URL

    @Column(nullable = false)
    @Builder.Default
    private Boolean isRecordingReady = false;  // 录音是否就绪

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private SessionStatus status = SessionStatus.PENDING;

    private LocalDateTime startTime;
    private LocalDateTime endTime;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
    }

    public enum GameType {
        TEAM_DEATHMATCH,    // 团队死亡竞赛
        BATTLE_ROYALE,      // 大逃杀
        CAPTURE_FLAG,       // 夺旗战
        SURVIVAL           // 生存模式
    }

    public enum SessionStatus {
        PENDING,   // 等待开始
        PLAYING,   // 进行中
        FINISHED,  // 已结束
        RECORDED   // 已录制
    }
}
