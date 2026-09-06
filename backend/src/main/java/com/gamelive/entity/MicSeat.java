package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

@Entity
@Table(name = "mic_seats")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MicSeat {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id", nullable = false)
    private Room room;

    @Column(nullable = false)
    private Integer seatIndex;  // 麦位序号 (0-7)

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id")
    private User user;  // 占用麦位的用户

    @Column(nullable = false)
    @Builder.Default
    private Boolean isOccupied = false;  // 是否被占用

    @Column(nullable = false)
    @Builder.Default
    private Boolean isMuted = false;  // 是否静音

    @Column(nullable = false)
    @Builder.Default
    private Boolean isLocked = false;  // 是否锁定

    @Column(nullable = false)
    @Builder.Default
    private Boolean canSpeak = true;  // 能否说话

    private LocalDateTime occupiedTime;  // 占用时间

    private LocalDateTime createTime;

    private LocalDateTime updateTime;

    @PrePersist
    protected void onCreate() {
        createTime = LocalDateTime.now();
        updateTime = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        updateTime = LocalDateTime.now();
    }
}
