package com.gamelive.controller;

import com.gamelive.entity.Room;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.CircleVisibilityService;
import com.gamelive.service.RoomService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.messaging.handler.annotation.DestinationVariable;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.Map;

/**
 * WebSocket 控制器
 * 处理客户端发送的实时消息
 *
 * <p>P0-1：房间级实时通道补上圈层拦截。原先任何登录用户都能：
 * <ul>
 *   <li>向 {@code /topic/room/{roomId}} 推送聊天消息</li>
 *   <li>广播 USER_JOINED / USER_LEFT 事件</li>
 * </ul>
 * 即使 REST 侧已被三级拦截，圈内房间的聊天内容仍可从这条通道被写入和围观。</p>
 *
 * <p>判定使用 {@link CircleVisibilityService#accessLevelFor}（数据库直查），
 * 因为 {@code @MessageMapping} 不在 Servlet 拦截链上，拿不到 {@code CircleContext}。</p>
 */
@RestController
@RequestMapping("/api/ws")
@RequiredArgsConstructor
@Slf4j
public class WebSocketController {

    private final SimpMessagingTemplate messagingTemplate;
    private final CustomUserDetailsService userDetailsService;
    private final RoomService roomService;
    private final CircleVisibilityService circleVisibilityService;

    /**
     * 发送房间消息
     *
     * <p>注意：这里用 {@link SimpMessagingTemplate} 显式发送而不是 {@code @SendTo}，
     * 这样在被拦截时可以 return 而不往 topic 推送空消息。</p>
     */
    @MessageMapping("/room/{roomId}/message")
    public void sendRoomMessage(
            @DestinationVariable String roomId,
            Authentication authentication,
            @Payload Map<String, Object> message) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        if (!canAccessRoom(roomId, user)) {
            log.warn("圈外用户 {} 试图向房间 {} 发送聊天消息，已丢弃", user.getId(), roomId);
            return;
        }

        Map<String, Object> payload = new HashMap<>(message);
        payload.put("sender", authentication.getName());
        payload.put("timestamp", System.currentTimeMillis());

        log.debug("Room message from {} to {}: {}", authentication.getName(), roomId, payload);
        messagingTemplate.convertAndSend("/topic/room/" + roomId, payload);
    }

    /**
     * 发送私聊消息
     */
    @MessageMapping("/user/{userId}/message")
    public void sendPrivateMessage(
            @DestinationVariable Long userId,
            Authentication authentication,
            @Payload Map<String, Object> message) {

        String username = authentication.getName();
        message.put("sender", username);
        message.put("timestamp", System.currentTimeMillis());

        messagingTemplate.convertAndSend("/user/" + userId + "/queue/messages", message);
        log.debug("Private message from {} to {}: {}", username, userId, message);
    }

    /**
     * 加入房间
     */
    @PostMapping("/room/{roomId}/join")
    public Map<String, Object> joinRoom(
            @PathVariable String roomId,
            Authentication authentication) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        Room room = roomService.getRoomEntity(roomId);
        String access = circleVisibilityService.accessLevelFor(room, user.getId());
        if ("INVISIBLE".equals(access)) {
            // 不告知房间是否存在
            log.info("用户 {} 尝试加入不可见房间 {}", user.getId(), roomId);
            return Map.of("success", false, "message", "Room not found");
        }
        if (!"OK".equals(access)) {
            return Map.of("success", false, "message", "仅圈内成员可加入");
        }

        String username = authentication.getName();
        log.info("User {} joining room {}", username, roomId);

        // 通知房间内其他人
        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/events", Map.of(
                "type", "USER_JOINED",
                "user", username,
                "timestamp", System.currentTimeMillis()
        ));

        return Map.of(
                "success", true,
                "roomId", roomId
        );
    }

    /**
     * 离开房间
     */
    @PostMapping("/room/{roomId}/leave")
    public Map<String, Object> leaveRoom(
            @PathVariable String roomId,
            Authentication authentication) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        Room room = roomService.getRoomEntity(roomId);
        String access = circleVisibilityService.accessLevelFor(room, user.getId());
        if (!"OK".equals(access)) {
            return Map.of("success", false, "message", "无法离开该房间");
        }

        String username = authentication.getName();
        log.info("User {} leaving room {}", username, roomId);

        messagingTemplate.convertAndSend("/topic/room/" + roomId + "/events", Map.of(
                "type", "USER_LEFT",
                "user", username,
                "timestamp", System.currentTimeMillis()
        ));

        return Map.of(
                "success", true,
                "roomId", roomId
        );
    }

    // ==================== 私有方法 ====================

    /**
     * 实时通道可见性校验（房间不存在或非 OK 一律拒绝）
     */
    private boolean canAccessRoom(String roomId, User user) {
        Room room = roomService.getRoomEntity(roomId);
        return "OK".equals(circleVisibilityService.accessLevelFor(room, user.getId()));
    }
}
