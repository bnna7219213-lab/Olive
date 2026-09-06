package com.gamelive.circle;

import com.gamelive.service.CircleService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 圈层感知的 WebSocket 消息广播器
 * 推送消息前检查接收者的圈归属，实现第三级运行时拦截
 */
@Component
@Slf4j
@RequiredArgsConstructor
public class CircleAwareBroadcaster {

    private final RedisTemplate<String, Object> redisTemplate;

    /**
     * 向房间广播消息 —— 自动过滤圈外用户
     */
    public void broadcastToRoom(String roomId, Object message) {
        // 获取房间所属圈
        String circleId = getRoomCircle(roomId);

        // 获取房间内所有 WebSocket 连接
        Set<WebSocketSession> sessions = SessionManager.getSessionsByRoom(roomId);

        for (WebSocketSession session : sessions) {
            Long userId = SessionManager.getUserId(session);

            // 公开房间：所有人都推送
            if (circleId == null) {
                sendMessage(session, message);
                continue;
            }

            // 检查是否在圈内
            boolean inCircle = isUserInCircle(userId, circleId);

            if (inCircle) {
                sendMessage(session, message);
            } else {
                // 圈外用户：发送拦截通知
                if (!SessionManager.isAlreadyNotified(session)) {
                    sendMessage(session, Map.of(
                        "type", "CIRCLE_RESTRICTED",
                        "message", "你无权查看此房间内容",
                        "autoExit", true,
                        "countdown", 3
                    ));
                    SessionManager.markNotified(session);
                }
            }
        }
    }

    /**
     * 检查用户是否在线
     */
    public boolean isUserOnline(Long userId) {
        return SessionManager.isOnline(userId);
    }

    private boolean isUserInCircle(Long userId, String circleId) {
        if (userId == null || circleId == null) return false;
        String cacheKey = "user:circles:" + userId;
        Boolean isMember = redisTemplate.opsForSet().isMember(cacheKey, circleId);
        return Boolean.TRUE.equals(isMember);
    }

    private String getRoomCircle(String roomId) {
        String cacheKey = "room:circle:" + roomId;
        Object circleId = redisTemplate.opsForValue().get(cacheKey);
        return circleId != null ? circleId.toString() : null;
    }

    private void sendMessage(WebSocketSession session, Object message) {
        try {
            if (session.isOpen()) {
                String json = new com.fasterxml.jackson.databind.ObjectMapper()
                    .writeValueAsString(message);
                session.sendMessage(new TextMessage(json));
            }
        } catch (Exception e) {
            log.warn("发送 WebSocket 消息失败: {}", e.getMessage());
        }
    }

    /**
     * 实时踢出：用户被移出圈后立即处理
     */
    public void forceCircleCheck(Long userId, String circleId) {
        // 查找该圈下所有直播中的房间
        Set<String> roomIds = SessionManager.getRoomIdsByCircle(circleId);
        for (String roomId : roomIds) {
            WebSocketSession session = SessionManager.getSession(roomId, userId);
            if (session != null && session.isOpen()) {
                sendMessage(session, Map.of(
                    "type", "CIRCLE_REMOVED",
                    "message", "你已不在该圈内，即将退出房间",
                    "autoExit", true,
                    "countdown", 3
                ));
                // 延迟关闭连接
                new java.util.Timer().schedule(
                    new java.util.TimerTask() {
                        @Override
                        public void run() {
                            try {
                                if (session.isOpen()) {
                                    session.close(CloseStatus.NORMAL);
                                }
                            } catch (Exception e) {
                                log.warn("关闭会话失败: {}", e.getMessage());
                            }
                        }
                    }, 3000
                );
            }
        }
    }
}
