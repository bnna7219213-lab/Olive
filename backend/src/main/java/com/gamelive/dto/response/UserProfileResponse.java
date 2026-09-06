package com.gamelive.dto.response;

import com.gamelive.entity.User;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 用户资料响应
 */
@Data
public class UserProfileResponse {

    private Long id;
    private String username;
    private String nickname;
    private String email;
    private String avatar;
    private String bio;
    private String gender;
    private String birthday;
    private String location;
    private Long coinBalance;
    private Long followingCount;
    private Long followerCount;
    private Long postCount;
    private String role;
    private LocalDateTime createdAt;
    private LocalDateTime lastLoginAt;
    private Boolean isFollowed; // 当前登录用户是否关注了此用户

    public static UserProfileResponse fromEntity(User user) {
        UserProfileResponse response = new UserProfileResponse();
        response.setId(user.getId());
        response.setUsername(user.getUsername());
        response.setNickname(user.getNickname());
        response.setEmail(user.getEmail());
        response.setAvatar(user.getAvatar());
        // User 实体暂无 bio 列
        response.setBio(null);
        // User.gender 是枚举，转字符串用 name()，未知/空值保持 null
        response.setGender(user.getGender() != null ? user.getGender().name() : null);
        // User 实体暂无 birthday 列
        response.setBirthday(null);
        // User 实体用四级地区字段，拼接成展示用 location
        response.setLocation(buildLocation(user));
        response.setCoinBalance(user.getCoins());
        response.setRole(user.getRole() != null ? user.getRole().name() : null);
        response.setCreatedAt(user.getCreateTime());
        response.setLastLoginAt(user.getLastLoginTime());
        return response;
    }

    /**
     * 由 User 的地区字段（国家/省/市/区）拼接展示用 location。
     * 全部为空时返回 null，兼容老数据。
     */
    private static String buildLocation(User user) {
        String[] parts = {
                user.getRegionCountry(),
                user.getRegionProvince(),
                user.getRegionCity(),
                user.getRegionDistrict()
        };
        StringBuilder sb = new StringBuilder();
        for (String part : parts) {
            if (part != null && !part.trim().isEmpty()) {
                if (sb.length() > 0) {
                    sb.append(" ");
                }
                sb.append(part.trim());
            }
        }
        return sb.length() > 0 ? sb.toString() : null;
    }

    public UserProfileResponse withFollowStats(Long followingCount, Long followerCount, Long postCount) {
        this.followingCount = followingCount;
        this.followerCount = followerCount;
        this.postCount = postCount;
        return this;
    }

    public UserProfileResponse withFollowed(Boolean isFollowed) {
        this.isFollowed = isFollowed;
        return this;
    }
}
