package com.gamelive.dto.response;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

/**
 * 后台管理统计数据响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AdminStatsResponse {

    // ============ 概览统计 ============
    private OverviewStats overview;
    
    // ============ 房间统计 ============
    private List<RoomStats> liveRooms;
    private List<RoomStats> popularRooms;
    
    // ============ 礼物统计 ============
    private List<GiftStats> topGifts;
    private List<GiftStats> topReceivers;
    // 送礼最多的用户（AdminStatsService.getTopSenders 产出）。
    // 原先服务里调用了 .topSenders(...) 但 DTO 没有这个字段，属历史编译错误。
    private List<GiftStats> topSenders;
    private Long todayGiftDiamonds;
    private Long totalGiftDiamonds;
    
    // ============ 用户统计 ============
    private List<UserStats> topUsers;
    private Long todayNewUsers;
    private Long totalUsers;
    
    // ============ 图表数据 ============
    private List<ChartData> viewerTrend;
    private List<ChartData> giftTrend;
    
    // ============ 概览统计内部类 ============
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class OverviewStats {
        private long totalRooms;
        private long liveRooms;
        private long totalViewers;
        private long totalUsers;
        private long todayGifts;
        private long todayGiftValue;
        private long todayNewUsers;
    }
    
    // ============ 房间统计内部类 ============
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class RoomStats {
        private String roomId;
        private String roomName;
        private String anchorName;
        private Integer currentOnline;
        private Integer maxOnline;
        private String status;
        private LocalDateTime createTime;
        private Long totalGifts;
    }
    
    // ============ 礼物统计内部类 ============
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class GiftStats {
        private Long userId;
        private String username;
        private String nickname;
        private String avatar;
        private Long totalDiamonds;
        private Long totalGifts;
        private Long todayDiamonds;
        private Long rank;
    }
    
    // ============ 用户统计内部类 ============
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class UserStats {
        private Long id;
        private String username;
        private String nickname;
        private String avatar;
        private Long coins;
        private Long diamonds;
        private Integer level;
        private Long totalGiftSent;
        private Long totalGiftReceived;
        private LocalDateTime lastLoginTime;
    }
    
    // ============ 图表数据内部类 ============
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ChartData {
        private String date;
        private String label;
        private Long value;
        private Map<String, Object> extra;
    }
}
