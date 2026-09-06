package com.gamelive.service;

import com.gamelive.dto.response.MicSeatResponse;
import com.gamelive.entity.MicSeat;
import com.gamelive.entity.Room;
import com.gamelive.entity.User;
import com.gamelive.repository.MicSeatRepository;
import com.gamelive.repository.RoomRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;

/**
 * 麦位管理服务
 * "管家"功能：管理8个麦位的状态
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class MicSeatService {

    private final MicSeatRepository micSeatRepository;
    private final RoomRepository roomRepository;
    private final RedisTemplate<String, Object> redisTemplate;
    private final WebSocketService webSocketService;

    private static final String MIC_SEAT_KEY = "mic_seat:";
    private static final String ROOM_USERS_KEY = "room_users:";

    /**
     * 初始化房间麦位
     */
    @Transactional
    public void initializeSeats(Room room) {
        for (int i = 0; i < room.getMaxSeats(); i++) {
            MicSeat seat = MicSeat.builder()
                    .room(room)
                    .seatIndex(i)
                    .isOccupied(false)
                    .isMuted(false)
                    .isLocked(false)
                    .canSpeak(true)
                    .build();
            micSeatRepository.save(seat);

            // 初始化 Redis 缓存
            String seatKey = MIC_SEAT_KEY + room.getRoomId() + ":" + i;
            Map<String, Object> seatData = new HashMap<>();
            seatData.put("occupied", false);
            seatData.put("locked", false);
            seatData.put("muted", false);
            redisTemplate.opsForHash().putAll(seatKey, seatData);
            redisTemplate.expire(seatKey, 24, TimeUnit.HOURS);
        }
        log.info("Initialized {} seats for room: {}", room.getMaxSeats(), room.getRoomId());
    }

    /**
     * 申请上麦
     */
    @Transactional
    public MicSeatResponse applyForMic(String roomId, User user, Integer preferredSeat) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        // 检查是否已在麦上
        if (micSeatRepository.findByRoomIdAndUserId(roomId, user.getId()).isPresent()) {
            throw new RuntimeException("You are already on mic");
        }

        // 检查房间是否允许上麦
        if (!room.getAllowJoinMic()) {
            throw new RuntimeException("Mic joining is not allowed");
        }

        // 查找可用麦位
        Integer seatIndex = preferredSeat;
        if (seatIndex == null) {
            // 申请空位
            List<MicSeat> availableSeats = micSeatRepository.findAvailableSeats(roomId);
            if (availableSeats.isEmpty()) {
                throw new RuntimeException("No available seats");
            }
            seatIndex = availableSeats.get(0).getSeatIndex();
        } else {
            // 申请指定位置
            MicSeat seat = micSeatRepository.findByRoomIdAndSeatIndex(roomId, seatIndex)
                    .orElseThrow(() -> new RuntimeException("Seat not found"));
            if (seat.getIsOccupied() || seat.getIsLocked()) {
                throw new RuntimeException("Seat is not available");
            }
        }

        // 占用麦位
        MicSeat seat = micSeatRepository.findByRoomIdAndSeatIndex(roomId, seatIndex)
                .orElseThrow(() -> new RuntimeException("Seat not found"));
        seat.setUser(user);
        seat.setIsOccupied(true);
        seat.setOccupiedTime(LocalDateTime.now());
        seat = micSeatRepository.save(seat);

        // 更新 Redis
        String seatKey = MIC_SEAT_KEY + roomId + ":" + seatIndex;
        Map<String, Object> seatData = new HashMap<>();
        seatData.put("userId", user.getId());
        seatData.put("username", user.getUsername());
        seatData.put("occupied", true);
        seatData.put("occupiedTime", System.currentTimeMillis());
        redisTemplate.opsForHash().putAll(seatKey, seatData);

        // 记录用户在房间
        String roomUsersKey = ROOM_USERS_KEY + roomId;
        redisTemplate.opsForSet().add(roomUsersKey, user.getId().toString());

        // 广播麦位变化
        webSocketService.notifyMicSeatChange(roomId, MicSeatResponse.fromEntity(seat));

        log.info("User {} joined mic seat {} in room {}", user.getUsername(), seatIndex, roomId);
        return MicSeatResponse.fromEntity(seat);
    }

    /**
     * 下麦
     */
    @Transactional
    public void leaveMic(String roomId, User user) {
        MicSeat seat = micSeatRepository.findByRoomIdAndUserId(roomId, user.getId())
                .orElseThrow(() -> new RuntimeException("You are not on mic"));

        Long userId = seat.getUser().getId();
        Integer seatIndex = seat.getSeatIndex();

        seat.setUser(null);
        seat.setIsOccupied(false);
        seat.setOccupiedTime(null);
        seat.setIsMuted(false);
        micSeatRepository.save(seat);

        // 更新 Redis
        String seatKey = MIC_SEAT_KEY + roomId + ":" + seatIndex;
        redisTemplate.delete(seatKey);

        // 从房间用户中移除
        String roomUsersKey = ROOM_USERS_KEY + roomId;
        redisTemplate.opsForSet().remove(roomUsersKey, userId.toString());

        // 广播麦位变化
        webSocketService.notifyMicSeatChange(roomId, MicSeatResponse.fromEntity(seat));

        log.info("User {} left mic seat {} in room {}", user.getUsername(), seatIndex, roomId);
    }

    /**
     * 锁定/解锁麦位（房主操作）
     */
    @Transactional
    public MicSeatResponse toggleSeatLock(String roomId, Integer seatIndex, boolean lock) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        MicSeat seat = micSeatRepository.findByRoomIdAndSeatIndex(roomId, seatIndex)
                .orElseThrow(() -> new RuntimeException("Seat not found"));

        seat.setIsLocked(lock);
        seat = micSeatRepository.save(seat);

        // 更新 Redis
        String seatKey = MIC_SEAT_KEY + roomId + ":" + seatIndex;
        redisTemplate.opsForHash().put(seatKey, "locked", lock);

        // 如果锁定且有人，需要踢人
        if (lock && seat.getIsOccupied() && seat.getUser() != null) {
            seat.setUser(null);
            seat.setIsOccupied(false);
            seat.setOccupiedTime(null);
            seat = micSeatRepository.save(seat);
            redisTemplate.delete(seatKey);

            // 通知被踢用户
            webSocketService.sendToUser(seat.getUser().getId(), "KICKED_FROM_SEAT", 
                    Map.of("roomId", roomId, "seatIndex", seatIndex));
        }

        webSocketService.notifyMicSeatChange(roomId, MicSeatResponse.fromEntity(seat));
        return MicSeatResponse.fromEntity(seat);
    }

    /**
     * 静音/取消静音
     */
    @Transactional
    public MicSeatResponse toggleMute(String roomId, User user) {
        MicSeat seat = micSeatRepository.findByRoomIdAndUserId(roomId, user.getId())
                .orElseThrow(() -> new RuntimeException("You are not on mic"));

        seat.setIsMuted(!seat.getIsMuted());
        seat.setCanSpeak(!seat.getIsMuted());
        seat = micSeatRepository.save(seat);

        // 更新 Redis
        String seatKey = MIC_SEAT_KEY + roomId + ":" + seat.getSeatIndex();
        redisTemplate.opsForHash().put(seatKey, "muted", seat.getIsMuted());

        webSocketService.notifyMicSeatChange(roomId, MicSeatResponse.fromEntity(seat));
        return MicSeatResponse.fromEntity(seat);
    }

    /**
     * 禁言/取消禁言（房主操作）
     */
    @Transactional
    public MicSeatResponse toggleSilence(String roomId, Integer seatIndex) {
        MicSeat seat = micSeatRepository.findByRoomIdAndSeatIndex(roomId, seatIndex)
                .orElseThrow(() -> new RuntimeException("Seat not found"));

        seat.setCanSpeak(!seat.getCanSpeak());
        seat = micSeatRepository.save(seat);

        // 更新 Redis
        String seatKey = MIC_SEAT_KEY + roomId + ":" + seatIndex;
        redisTemplate.opsForHash().put(seatKey, "canSpeak", seat.getCanSpeak());

        webSocketService.notifyMicSeatChange(roomId, MicSeatResponse.fromEntity(seat));
        return MicSeatResponse.fromEntity(seat);
    }

    /**
     * 清空所有麦位
     */
    @Transactional
    public void clearAllSeats(String roomId) {
        micSeatRepository.clearAllSeats(roomId);
        
        // 清理 Redis
        Room room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room != null) {
            for (int i = 0; i < room.getMaxSeats(); i++) {
                redisTemplate.delete(MIC_SEAT_KEY + roomId + ":" + i);
            }
        }
        
        log.info("Cleared all seats for room: {}", roomId);
    }

    /**
     * 获取房间在线用户数
     */
    public Long getRoomOnlineCount(String roomId) {
        String roomUsersKey = ROOM_USERS_KEY + roomId;
        return redisTemplate.opsForSet().size(roomUsersKey);
    }

    /**
     * 获取所有麦位信息
     */
    @Transactional(readOnly = true)
    public List<MicSeatResponse> getAllSeats(String roomId) {
        return micSeatRepository.findByRoomId(roomId).stream()
                .map(MicSeatResponse::fromEntity)
                .collect(Collectors.toList());
    }
}
