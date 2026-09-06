package com.gamelive.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.util.Date;

/**
 * 直播历史记录
 */
@Entity
@Table(name = "live_histories")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class LiveHistory {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "user_id", nullable = false)
    private String userId;    // 主播ID

    @Column(name = "room_id")
    private String roomId;    // 房间ID

    @Column(length = 255)
    private String title;     // 直播标题

    @Column(name = "cover_url", length = 500)
    private String coverUrl;  // 封面URL

    @Column(name = "live_type", length = 64)
    private String liveType;  // 直播类型

    @Column(name = "peak_viewers")
    private Integer peakViewers;  // 峰值观看人数

    @Column(name = "started_at")
    private Date startedAt;   // 开播时间

    @Column(name = "ended_at")
    private Date endedAt;     // 下播时间
}
