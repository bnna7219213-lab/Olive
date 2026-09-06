package com.gamelive.service;

import com.gamelive.dto.response.MicSeatResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;

import java.util.Map;

/**
 * WebSocket 服务
 * 处理实时消息推送
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class WebSocketService {

    private final SimpMessagingTemplate messagingTemplate;

    /**
     * 通知房间麦位变化
     */
    public void notifyMicSeatChange(String roomId, MicSeatResponse seat) {
        Map<String, Object> message = Map.of(
                "type", "MIC_SEAT_CHANGED",
                "seat", seat,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/mic", message);
        log.debug("Notified mic seat change in room {}: {}", roomId, seat.getSeatIndex());
    }

    /**
     * 通知房间更新（开播、结束等）
     */
    public void notifyRoomUpdate(String roomId, String eventType, Object data) {
        Map<String, Object> message = Map.of(
                "type", eventType,
                "data", data != null ? data : Map.of(),
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/events", message);
        log.debug("Notified room update in {}: {}", roomId, eventType);
    }

    /**
     * 发送礼物特效
     */
    public void notifyGift(String roomId, Map<String, Object> giftData) {
        Map<String, Object> message = Map.of(
                "type", "GIFT_RECEIVED",
                "data", giftData,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/gifts", message);
        log.debug("Notified gift in room {}: {}", roomId, giftData.get("giftName"));
    }

    /**
     * 发送系统公告
     */
    public void notifyRoomAnnouncement(String roomId, String announcement) {
        Map<String, Object> message = Map.of(
                "type", "ANNOUNCEMENT",
                "content", announcement,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/events", message);
    }

    /**
     * 发送惩罚通知
     */
    public void notifyPunishment(Long userId, String reason) {
        Map<String, Object> message = Map.of(
                "type", "PUNISHMENT",
                "reason", reason,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/user/" + userId + "/queue/notifications", message);
        log.debug("Notified punishment to user {}: {}", userId, reason);
    }

    /**
     * 发送踢出通知
     */
    public void sendToUser(Long userId, String eventType, Map<String, Object> data) {
        Map<String, Object> message = Map.of(
                "type", eventType,
                "data", data,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/user/" + userId + "/queue/messages", message);
        log.debug("Sent {} to user {}", eventType, userId);
    }

    /**
     * 广播给所有在线用户
     */
    public void broadcastToAll(String eventType, Map<String, Object> data) {
        Map<String, Object> message = Map.of(
                "type", eventType,
                "data", data,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/global", message);
    }

    /**
     * 发送游戏开始通知
     */
    public void notifyGameStart(String roomId, String sessionId) {
        Map<String, Object> message = Map.of(
                "type", "GAME_STARTED",
                "sessionId", sessionId,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/game", message);
        log.info("Notified game start in room {}, session {}", roomId, sessionId);
    }

    /**
     * 发送游戏结束通知
     */
    public void notifyGameEnd(String roomId, String sessionId, Map<String, Object> results) {
        Map<String, Object> message = Map.of(
                "type", "GAME_ENDED",
                "sessionId", sessionId,
                "results", results,
                "timestamp", System.currentTimeMillis()
        );
        
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/game", message);
        log.info("Notified game end in room {}, session {}", roomId, sessionId);
    }
}
