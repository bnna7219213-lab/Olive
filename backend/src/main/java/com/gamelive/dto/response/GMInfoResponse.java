package com.gamelive.dto.response;

import com.gamelive.entity.RoomGM;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;
import java.util.List;

/**
 * GM信息响应DTO
 * 
 * 注意：此响应仅返回给GM用户自己和平台管理员
 * 普通用户无法获取任何GM信息
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GMInfoResponse {

    private Long id;
    private String roomId;
    private String roomName;
    private Long userId;
    private String username;
    private String nickname;
    private String avatar;
    private String gmType;
    private List<String> permissions;
    private LocalDateTime effectiveTime;
    private LocalDateTime expireTime;
    private Boolean enabled;
    private LocalDateTime createTime;

    public static GMInfoResponse fromEntity(RoomGM gm) {
        return GMInfoResponse.builder()
                .id(gm.getId())
                .roomId(gm.getRoom().getRoomId())
                .roomName(gm.getRoom().getName())
                .userId(gm.getUser().getId())
                .username(gm.getUser().getUsername())
                .nickname(gm.getUser().getNickname())
                .avatar(gm.getUser().getAvatar())
                .gmType(gm.getGmType().name())
                .permissions(parsePermissions(gm.getPermissions()))
                .effectiveTime(gm.getEffectiveTime())
                .expireTime(gm.getExpireTime())
                .enabled(gm.getEnabled())
                .createTime(gm.getCreateTime())
                .build();
    }

    private static List<String> parsePermissions(String permissions) {
        if (permissions == null || permissions.isEmpty()) {
            return List.of();
        }
        try {
            return List.of(permissions.replace("[", "").replace("]", "")
                    .replace("\"", "").split(","));
        } catch (Exception e) {
            return List.of();
        }
    }
}
