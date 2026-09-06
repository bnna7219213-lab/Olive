package com.gamelive.dto.response;

import com.gamelive.entity.Room;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RoomResponse {
    private Long id;
    private String roomId;
    private String name;
    private String description;
    private String coverImage;
    private UserProfile anchor;
    private Integer maxSeats;
    private Integer currentOnline;
    private Integer occupiedSeats;
    private String status;
    private Boolean isPrivate;
    private Boolean allowGift;
    private Boolean allowJoinMic;
    private LocalDateTime createTime;
    private List<MicSeatResponse> seats;

    // ============================================================
    // 圈层字段（V5）
    // ============================================================
    /** 所属圈 ID（null = 公开房间） */
    private String circleId;
    /** 可见性级别：CIRCLE_ONLY / CIRCLE_MASK / PUBLIC */
    private String visibilityLevel;
    /** 是否被遮罩（第二级拦截时为 true） */
    @Builder.Default
    private Boolean masked = false;
    /** 遮罩原因 */
    private String maskReason;
    /** 是否可进入 */
    @Builder.Default
    private Boolean accessible = true;

    public static RoomResponse fromEntity(Room room) {
        return RoomResponse.builder()
                .id(room.getId())
                .roomId(room.getRoomId())
                .name(room.getName())
                .description(room.getDescription())
                .coverImage(room.getCoverImage())
                .anchor(UserProfile.fromEntity(room.getAnchor()))
                .maxSeats(room.getMaxSeats())
                .currentOnline(room.getCurrentOnline())
                .status(room.getStatus().name())
                .isPrivate(room.getIsPrivate())
                .allowGift(room.getAllowGift())
                .allowJoinMic(room.getAllowJoinMic())
                .createTime(room.getCreateTime())
                .circleId(room.getCircleId())
                .visibilityLevel(room.getVisibilityLevel())
                .masked(false)
                .accessible(true)
                .build();
    }

    public static RoomResponse fromEntity(Room room, int occupiedSeats) {
        RoomResponse response = fromEntity(room);
        response.setOccupiedSeats(occupiedSeats);
        return response;
    }
}
