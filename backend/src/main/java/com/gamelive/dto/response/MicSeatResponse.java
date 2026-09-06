package com.gamelive.dto.response;

import com.gamelive.entity.MicSeat;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MicSeatResponse {
    private Integer seatIndex;
    private UserProfile user;
    private Boolean isOccupied;
    private Boolean isMuted;
    private Boolean isLocked;
    private Boolean canSpeak;
    private LocalDateTime occupiedTime;
    
    public static MicSeatResponse fromEntity(MicSeat seat) {
        MicSeatResponse response = MicSeatResponse.builder()
                .seatIndex(seat.getSeatIndex())
                .isOccupied(seat.getIsOccupied())
                .isMuted(seat.getIsMuted())
                .isLocked(seat.getIsLocked())
                .canSpeak(seat.getCanSpeak())
                .occupiedTime(seat.getOccupiedTime())
                .build();
        
        if (seat.getUser() != null) {
            response.setUser(UserProfile.fromEntity(seat.getUser()));
        }
        
        return response;
    }
}
