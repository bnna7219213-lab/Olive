package com.gamelive.dto.response;

import com.gamelive.entity.RoomMember;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import java.time.LocalDateTime;

/**
 * 房间成员响应DTO
 * 
 * 注意：
 * 1. 普通用户看到的列表不包含隐身成员（isInvisible=true的用户）
 * 2. GM用户可以额外看到隐身成员列表
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RoomMemberResponse {

    private Long userId;
    private String username;
    private String nickname;
    private String avatar;
    private String memberType;
    private LocalDateTime joinTime;
    private Long totalOnlineSeconds;
    private Boolean isOnline;
    private Boolean isGM; // 是否是GM（仅对其他GM可见）
    private Boolean isInvisible; // 是否隐身（仅对GM可见）

    public static RoomMemberResponse fromEntity(RoomMember member) {
        return fromEntity(member, false);
    }

    public static RoomMemberResponse fromEntity(RoomMember member, boolean isViewerGM) {
        RoomMemberResponseBuilder builder = RoomMemberResponse.builder()
                .userId(member.getUser().getId())
                .username(member.getUser().getUsername())
                .nickname(member.getUser().getNickname())
                .avatar(member.getUser().getAvatar())
                .memberType(member.getMemberType().name())
                .joinTime(member.getJoinTime())
                .totalOnlineSeconds(member.getTotalOnlineSeconds())
                .isOnline(member.getIsOnline());

        // 只有GM才能看到隐身标记
        if (isViewerGM && member.getIsInvisible()) {
            builder.isInvisible(true);
            builder.isGM(member.getMemberType() == RoomMember.MemberType.GM);
        }

        return builder.build();
    }
}
