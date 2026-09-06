package com.gamelive.dto.response;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 后台管理 - 房间详情响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AdminRoomDetailResponse {

    private String roomId;
    private String name;
    private String description;
    private String coverImage;
    private String anchorUsername;
    private String anchorNickname;
    private String anchorAvatar;
    private Integer maxSeats;
    private Integer currentOnline;
    private Integer maxOnline;
    private String status;
    private Boolean isPrivate;
    private Boolean allowGift;
    private Boolean allowJoinMic;
    private LocalDateTime createTime;
    
    // 统计数据
    private Long totalGifts;
    private Long totalGiftDiamonds;
    private Long todayGifts;
    private Long todayGiftDiamonds;
    private Long totalMembers;
    private Long totalLiveHours;
    
    // 今日统计
    private Long todayViewers;
    private Long todayDuration;
}
