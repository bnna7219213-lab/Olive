package com.gamelive.dto.response;

import lombok.Data;
import java.util.Date;
import java.util.Map;

/**
 * 用户空间响应
 */
@Data
public class UserSpaceResponse {
    private String userId;
    private String userName;
    private String avatar;
    private String bio;               // 个人简介
    private int followerCount;        // 粉丝数
    private int followingCount;       // 关注数
    private int postCount;            // 帖子数
    private int liveCount;           // 直播场次
    private boolean isFollowing;      // 当前用户是否关注
    private LiveStatusResponse currentLive;  // 当前直播状态
    private Date createdAt;           // 注册时间

    @Data
    public static class LiveStatusResponse {
        private String roomId;
        private String title;
        private String coverUrl;
        private String liveType;
        private int viewerCount;
        private Date startedAt;

        public String getDuration() {
            if (startedAt == null) return "00:00";
            long seconds = (System.currentTimeMillis() - startedAt.getTime()) / 1000;
            long hours = seconds / 3600;
            long minutes = (seconds % 3600) / 60;
            long secs = seconds % 60;
            if (hours > 0) {
                return String.format("%d:%02d:%02d", hours, minutes, secs);
            }
            return String.format("%02d:%02d", minutes, secs);
        }
    }
}
