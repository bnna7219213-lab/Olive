package com.gamelive.dto.response;

import com.gamelive.entity.Circle;
import lombok.Builder;
import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 圈概要信息（列表用）
 */
@Data
@Builder
public class CircleResponse {

    private String circleId;
    private String name;
    private String description;
    private String circleType;
    private String inviteMode;
    private Integer maxMembers;
    private Long memberCount;
    private String avatar;
    private List<String> tags;
    private Long ownerId;
    private String ownerName;
    private Boolean isMember;     // 当前用户是否为成员
    private String memberRole;    // 当前用户在圈中的角色（null 若非成员）
    private Integer userTier;     // 当前用户在圈中的层等级
    private Integer currentInfoTier; // 圈当前信息保密层级
    private LocalDateTime createTime;

    public static CircleResponse fromEntity(Circle c, Long memberCount,
                                            boolean isMember, String memberRole,
                                            String ownerName) {
        return CircleResponse.builder()
            .circleId(c.getCircleId())
            .name(c.getName())
            .description(c.getDescription())
            .circleType(c.getCircleType() != null ? c.getCircleType().name() : "PRIVATE")
            .inviteMode(c.getInviteMode() != null ? c.getInviteMode().name() : "INVITE_ONLY")
            .maxMembers(c.getMaxMembers())
            .memberCount(memberCount)
            .avatar(c.getAvatar())
            .ownerId(c.getOwnerId())
            .ownerName(ownerName)
            .isMember(isMember)
            .memberRole(memberRole)
            .currentInfoTier(c.getCurrentInfoTier())
            .createTime(c.getCreateTime())
            .build();
    }
}
