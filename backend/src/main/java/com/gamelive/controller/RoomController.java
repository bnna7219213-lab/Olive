package com.gamelive.controller;

import com.gamelive.dto.request.CreateRoomRequest;
import com.gamelive.dto.request.MicApplyRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.MicSeatResponse;
import com.gamelive.dto.response.RoomMemberResponse;
import com.gamelive.dto.response.RoomResponse;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.MicSeatService;
import com.gamelive.service.RoomMemberService;
import com.gamelive.service.RoomService;
import com.gamelive.service.SrsCallbackService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 房间控制器
 */
@RestController
@RequestMapping("/api/rooms")
@RequiredArgsConstructor
@Slf4j
public class RoomController {

    private final RoomService roomService;
    private final MicSeatService micSeatService;
    private final SrsCallbackService srsCallbackService;
    private final CustomUserDetailsService userDetailsService;
    private final RoomMemberService roomMemberService;

    /**
     * 创建房间
     */
    @PostMapping
    public ResponseEntity<ApiResponse<Object>> createRoom(
            Authentication authentication,
            @Valid @RequestBody CreateRoomRequest request) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        RoomResponse room = roomService.createRoom(user, request);

        // 生成推流密钥
        String streamKey = srsCallbackService.generateStreamKey(room.getRoomId());

        return ResponseEntity.ok(ApiResponse.success(Map.of(
                "room", room,
                "streamKey", streamKey
        )));
    }

    /**
     * 获取房间详情
     *
     * <p>P0-1：应用圈层三级拦截。第一级拦截时返回 404，伪装成房间不存在。</p>
     */
    @GetMapping("/{roomId}")
    public ResponseEntity<ApiResponse<RoomResponse>> getRoom(@PathVariable String roomId) {
        RoomResponse room = roomService.getRoomByIdVisible(roomId);
        if (room == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(ApiResponse.error(404, "Room not found"));
        }
        return ResponseEntity.ok(ApiResponse.success(room));
    }

    /**
     * 获取房间麦位
     *
     * <p>P0-1：麦位是敏感数据（暴露座位占用状态），先过三级拦截。</p>
     */
    @GetMapping("/{roomId}/seats")
    public ResponseEntity<ApiResponse<List<MicSeatResponse>>> getRoomSeats(@PathVariable String roomId) {
        roomService.requireRoomVisible(roomId);
        List<MicSeatResponse> seats = roomService.getRoomSeats(roomId);
        return ResponseEntity.ok(ApiResponse.success(seats));
    }

    /**
     * 获取直播间列表
     *
     * <p>P0-1：应用圈层三级拦截。先全量过滤再分页，保证 totalElements 正确。</p>
     */
    @GetMapping
    public ResponseEntity<ApiResponse<Page<RoomResponse>>> getLiveRooms(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        Page<RoomResponse> rooms = roomService.getLiveRooms(page, size);
        return ResponseEntity.ok(ApiResponse.success(rooms));
    }

    /**
     * 获取指定圈的活跃直播间列表（圈内直播）
     * 圈外用户 → 返回空列表（不可见）
     */
    @GetMapping("/circle/{circleId}")
    public ResponseEntity<ApiResponse<List<RoomResponse>>> getCircleRooms(
            Authentication authentication,
            @PathVariable String circleId) {

        User user = authentication != null
            ? userDetailsService.loadUserEntityByUsername(authentication.getName())
            : null;

        List<RoomResponse> rooms = roomService.getCircleRooms(circleId, user);
        return ResponseEntity.ok(ApiResponse.success(rooms));
    }

    /**
     * 获取我的房间
     */
    @GetMapping("/my")
    public ResponseEntity<ApiResponse<List<RoomResponse>>> getMyRooms(Authentication authentication) {
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        List<RoomResponse> rooms = roomService.getUserRooms(user.getId());
        return ResponseEntity.ok(ApiResponse.success(rooms));
    }

    /**
     * 开播
     */
    @PostMapping("/{roomId}/start")
    public ResponseEntity<ApiResponse<RoomResponse>> startLive(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        RoomResponse room = roomService.startLive(roomId, user);
        return ResponseEntity.ok(ApiResponse.success(room));
    }

    /**
     * 结束直播
     */
    @PostMapping("/{roomId}/stop")
    public ResponseEntity<ApiResponse<RoomResponse>> stopLive(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        RoomResponse room = roomService.stopLive(roomId, user);
        return ResponseEntity.ok(ApiResponse.success(room));
    }

    /**
     * 申请上麦
     *
     * <p>P0-1：上麦前校验房间可见性。圈外用户对 CIRCLE_ONLY 房间 404，
     * 对 CIRCLE_MASK 房间 403。</p>
     */
    @PostMapping("/{roomId}/mic-apply")
    public ResponseEntity<ApiResponse<MicSeatResponse>> applyForMic(
            Authentication authentication,
            @PathVariable String roomId,
            @RequestBody(required = false) MicApplyRequest request) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        RoomResponse visible = roomService.requireRoomVisible(roomId);
        if (!Boolean.TRUE.equals(visible.getAccessible())) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(ApiResponse.error(403, "仅圈内成员可上麦"));
        }

        Integer seatIndex = request != null ? request.getSeatIndex() : null;

        MicSeatResponse seat = micSeatService.applyForMic(roomId, user, seatIndex);
        return ResponseEntity.ok(ApiResponse.success(seat));
    }

    /**
     * 下麦
     */
    @PostMapping("/{roomId}/mic-leave")
    public ResponseEntity<ApiResponse<Void>> leaveMic(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        micSeatService.leaveMic(roomId, user);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /**
     * 锁定/解锁麦位
     */
    @PostMapping("/{roomId}/seats/{seatIndex}/lock")
    public ResponseEntity<ApiResponse<MicSeatResponse>> toggleSeatLock(
            @PathVariable String roomId,
            @PathVariable Integer seatIndex,
            @RequestParam boolean lock) {

        MicSeatResponse seat = micSeatService.toggleSeatLock(roomId, seatIndex, lock);
        return ResponseEntity.ok(ApiResponse.success(seat));
    }

    /**
     * 静音/取消静音
     */
    @PostMapping("/{roomId}/mic-mute")
    public ResponseEntity<ApiResponse<MicSeatResponse>> toggleMute(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        MicSeatResponse seat = micSeatService.toggleMute(roomId, user);
        return ResponseEntity.ok(ApiResponse.success(seat));
    }

    /**
     * 获取直播统计
     */
    @GetMapping("/statistics")
    public ResponseEntity<ApiResponse<RoomService.RoomStatistics>> getStatistics() {
        RoomService.RoomStatistics stats = roomService.getStatistics();
        return ResponseEntity.ok(ApiResponse.success(stats));
    }

    // ==================== 房间成员管理 ====================

    /**
     * 加入房间
     *
     * <p>P0-1：接入圈层第三级拦截。CIRCLE_ONLY + 圈外 → 404；
     * CIRCLE_MASK + 圈外 → 403。
     * 校验放在 Controller 而非 RoomMemberService，避免与 RoomService 形成循环依赖
     * （RoomService 已持有 RoomMemberService）。</p>
     */
    @PostMapping("/{roomId}/join")
    public ResponseEntity<ApiResponse<RoomMemberResponse>> joinRoom(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        RoomResponse visible = roomService.requireRoomVisible(roomId);
        if (!Boolean.TRUE.equals(visible.getAccessible())) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(ApiResponse.error(403, "仅圈内成员可加入"));
        }

        var member = roomMemberService.joinRoom(roomId, user);

        return ResponseEntity.ok(ApiResponse.success(RoomMemberResponse.fromEntity(member)));
    }

    /**
     * 离开房间
     */
    @PostMapping("/{roomId}/leave")
    public ResponseEntity<ApiResponse<Void>> leaveRoom(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        roomMemberService.leaveRoom(roomId, user);

        return ResponseEntity.ok(ApiResponse.success("Left room successfully", null));
    }

    /**
     * 获取房间可见成员列表（对普通用户）
     *
     * <p>P0-1：成员列表属敏感数据，先过三级拦截。</p>
     */
    @GetMapping("/{roomId}/members")
    public ResponseEntity<ApiResponse<List<RoomMemberResponse>>> getRoomMembers(
            Authentication authentication,
            @PathVariable String roomId) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        roomService.requireRoomVisible(roomId);
        List<RoomMemberResponse> members = roomMemberService.getVisibleMembers(roomId, user.getId());

        return ResponseEntity.ok(ApiResponse.success(members));
    }

    /**
     * 获取房间在线人数（包含隐身GM）
     *
     * <p>P0-1：在线人数属敏感数据，先过三级拦截。</p>
     */
    @GetMapping("/{roomId}/online-count")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getOnlineCount(
            @PathVariable String roomId) {

        // 第一级拦截时 requireRoomVisible 抛 404；遮罩 VO 不返回任何人数
        RoomResponse visible = roomService.requireRoomVisible(roomId);
        if (!Boolean.TRUE.equals(visible.getAccessible())) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(ApiResponse.error(403, "仅圈内成员可查看在线人数"));
        }

        // Map.of 不接受 null 值：currentOnline 未初始化时按 0 处理
        int online = visible.getCurrentOnline() != null ? visible.getCurrentOnline() : 0;
        return ResponseEntity.ok(ApiResponse.success(Map.of(
                "visibleCount", online
        )));
    }
}
