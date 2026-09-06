package com.gamelive.dto.response;

import com.gamelive.entity.User;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UserProfile {
    private Long id;
    private String username;
    private String nickname;
    private String avatar;
    private Long coins;
    private Long diamonds;
    private Integer level;
    private Long totalGiftValue;
    private Long earnedGiftValue;
    private String role;
    private String gender;   // MALE / FEMALE / OTHER / PREFER_NOT_TO_SAY

    public static UserProfile fromEntity(User user) {
        return UserProfile.builder()
                .id(user.getId())
                .username(user.getUsername())
                .nickname(user.getNickname())
                .avatar(user.getAvatar())
                .coins(user.getCoins())
                .diamonds(user.getDiamonds())
                .level(user.getLevel())
                .totalGiftValue(user.getTotalGiftValue())
                .earnedGiftValue(user.getEarnedGiftValue())
                .role(user.getRole().name())
                .gender(user.getGender() != null ? user.getGender().name() : null)
                .build();
    }
}
