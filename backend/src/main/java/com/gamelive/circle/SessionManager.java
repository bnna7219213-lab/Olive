package com.gamelive.circle;

import org.springframework.web.socket.WebSocketSession;

import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArraySet;

/**
 * WebSocket 会话管理器
 * 管理房间-用户的会话映射关系
 */
public class SessionManager {

    // roomId -> sessionId -> session
    private static final Map<String, Map<String, WebSocketSession>> roomSessions = new ConcurrentHashMap<>();
    // sessionId -> userId
    private static final Map<String, Long> sessionUsers = new ConcurrentHashMap<>();
    // sessionId -> notified (是否已发送圈层拦截通知)
    private static final Map<String, Boolean> notifiedSessions = new ConcurrentHashMap<>();
    // circleId -> Set<roomId>
    private static final Map<String, Set<String>> circleRooms = new ConcurrentHashMap<>();
    // sessionId -> circleId (当前session所在的圈)
    private static final Map<String, String> sessionCircles = new ConcurrentHashMap<>();

    public static void addSession(String roomId, WebSocketSession session, Long userId) {
        roomSessions.computeIfAbsent(roomId, k -> new ConcurrentHashMap<>())
            .put(session.getId(), session);
        sessionUsers.put(session.getId(), userId);
    }

    public static void removeSession(String roomId, String sessionId) {
        Map<String, WebSocketSession> sessions = roomSessions.get(roomId);
        if (sessions != null) {
            sessions.remove(sessionId);
            if (sessions.isEmpty()) {
                roomSessions.remove(roomId);
            }
        }
        sessionUsers.remove(sessionId);
        notifiedSessions.remove(sessionId);
        sessionCircles.remove(sessionId);
    }

    public static Set<WebSocketSession> getSessionsByRoom(String roomId) {
        Map<String, WebSocketSession> sessions = roomSessions.get(roomId);
        return sessions != null ? new CopyOnWriteArraySet<>(sessions.values()) : Set.of();
    }

    public static WebSocketSession getSession(String roomId, Long userId) {
        Map<String, WebSocketSession> sessions = roomSessions.get(roomId);
        if (sessions == null) return null;
        return sessions.values().stream()
            .filter(s -> userId.equals(sessionUsers.get(s.getId())))
            .findFirst().orElse(null);
    }

    public static Long getUserId(WebSocketSession session) {
        return sessionUsers.get(session.getId());
    }

    public static boolean isOnline(Long userId) {
        return sessionUsers.containsValue(userId);
    }

    public static boolean isAlreadyNotified(WebSocketSession session) {
        return Boolean.TRUE.equals(notifiedSessions.get(session.getId()));
    }

    public static void markNotified(WebSocketSession session) {
        notifiedSessions.put(session.getId(), true);
    }

    public static void registerCircleRoom(String circleId, String roomId) {
        circleRooms.computeIfAbsent(circleId, k -> new CopyOnWriteArraySet<>()).add(roomId);
    }

    public static Set<String> getRoomIdsByCircle(String circleId) {
        return circleRooms.getOrDefault(circleId, Set.of());
    }

    public static void closeSession(String roomId, Long userId, String reason) {
        WebSocketSession session = getSession(roomId, userId);
        if (session != null && session.isOpen()) {
            try {
                session.close(org.springframework.web.socket.CloseStatus.NORMAL);
            } catch (Exception e) {
                // ignore
            }
        }
    }
}
