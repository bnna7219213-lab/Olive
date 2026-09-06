package com.gamelive.service;

import com.gamelive.circle.CircleContext;
import com.gamelive.dto.request.CreateRoomRequest;
import com.gamelive.dto.response.MicSeatResponse;
import com.gamelive.dto.response.RoomResponse;
import com.gamelive.entity.MicSeat;
import com.gamelive.entity.Room;
import com.gamelive.entity.User;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.MicSeatRepository;
import com.gamelive.repository.RoomRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * 房间管理服务
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class RoomService {

    private final RoomRepository roomRepository;
    private final MicSeatRepository micSeatRepository;
    private final UserRepository userRepository;
    private final CircleMemberRepository circleMemberRepository;
    private final MicSeatService micSeatService;
    private final WebSocketService webSocketService;
    private final GMLogService gmLogService;
    private final RoomMemberService roomMemberService;

    /**
     * 系统GM用户名（配置在application.yml中）
     */
    @Value("${olive.gm.system-username:system_gm_olive}")
    private String systemGMUsername;

    /**
     * 创建房间
     */
    @Transactional
    public RoomResponse createRoom(User anchor, CreateRoomRequest request) {
        // 生成唯一房间ID
        String roomId = "room_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);

        // 可见性级别：如果指定了 circleId 但未设置 visibilityLevel，默认 CIRCLE_ONLY
        String visibilityLevel = request.getVisibilityLevel();
        if (request.getCircleId() != null && visibilityLevel == null) {
            visibilityLevel = "CIRCLE_ONLY";
        }

        Room room = Room.builder()
                .roomId(roomId)
                .name(request.getName())
                .description(request.getDescription())
                .coverImage(request.getCoverImage())
                .anchor(anchor)
                .maxSeats(request.getMaxSeats() != null ? request.getMaxSeats() : 8)
                .isPrivate(request.getIsPrivate() != null ? request.getIsPrivate() : false)
                .password(request.getPassword())
                .circleId(request.getCircleId())
                .visibilityLevel(visibilityLevel != null ? visibilityLevel : "PUBLIC")
                .status(Room.RoomStatus.WAITING)
                .build();

        room = roomRepository.save(room);

        // 初始化麦位
        micSeatService.initializeSeats(room);

        // 创建系统GM和房主GM
        createRoomGMs(room, anchor);

        log.info("Room created: {} by user: {}", roomId, anchor.getUsername());
        return RoomResponse.fromEntity(room);
    }

    /**
     * 为房间创建GM
     * 1. 创建系统隐身GM
     * 2. 为房主创建GM身份
     */
    private void createRoomGMs(Room room, User anchor) {
        // 1. 获取或创建系统GM用户
        User systemGM = userRepository.findByUsername(systemGMUsername)
                .orElseGet(() -> {
                    // 创建系统GM用户（不会被删除，仅用于日志追踪）
                    User gmUser = User.builder()
                            .username(systemGMUsername)
                            .email("system_gm_" + room.getRoomId() + "@olive.internal")
                            .password("$2a$10$dummy_password_for_system_gm") // 随机密码
                            .nickname("System GM")
                            .role(User.UserRole.ADMIN) // 管理员权限
                            .isActive(true)
                            .build();
                    User saved = userRepository.save(gmUser);
                    log.info("Created system GM user for room {}", room.getRoomId());
                    return saved;
                });

        // 2. 创建系统GM（在房间内隐身）
        gmLogService.createSystemGM(room.getRoomId(), systemGM);

        // 3. 为房主创建GM身份
        gmLogService.createAnchorGM(room.getRoomId(), anchor);
    }

    /**
     * 获取房间详情
     */
    @Transactional(readOnly = true)
    public RoomResponse getRoomById(String roomId) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));

        int occupiedSeats = micSeatRepository.countOccupiedSeats(roomId);
        return RoomResponse.fromEntity(room, occupiedSeats);
    }

    /**
     * 获取房间实体（不做可见性过滤）
     *
     * <p>供 WebSocket/STOMP 等非 Servlet 拦截路径做数据库直查版可见性判定使用 ——
     * 那些处理器拿不到 {@link com.gamelive.circle.CircleContext}。</p>
     *
     * @return 房间不存在时返回 null
     */
    @Transactional(readOnly = true)
    public Room getRoomEntity(String roomId) {
        return roomRepository.findByRoomId(roomId).orElse(null);
    }

    /**
     * 获取房间麦位信息
     */
    @Transactional(readOnly = true)
    public List<MicSeatResponse> getRoomSeats(String roomId) {
        List<MicSeat> seats = micSeatRepository.findByRoomId(roomId);
        return seats.stream()
                .map(MicSeatResponse::fromEntity)
                .collect(Collectors.toList());
    }

    // ============================================================
    // 直播间列表（P0-1：已应用圈层三级拦截）
    // ============================================================

    /**
     * 获取直播间列表（已应用圈层三级拦截）。
     *
     * <p>必须先全量过滤再内存分页：若先 DB 分页后过滤，{@code totalElements} 会
     * 包含被拦截的房间，客户端分页计算会错乱。</p>
     */
    @Transactional(readOnly = true)
    public Page<RoomResponse> getLiveRooms(int page, int size) {
        List<RoomResponse> all = roomRepository.findLiveRooms().stream()
                .map(room -> RoomResponse.fromEntity(
                        room, micSeatRepository.countOccupiedSeats(room.getRoomId())))
                .collect(Collectors.toList());

        List<RoomResponse> visible = applyCircleFilter(all);

        int total = visible.size();
        int fromIndex = Math.min(page * size, total);
        int toIndex = Math.min(fromIndex + size, total);

        return new PageImpl<>(visible.subList(fromIndex, toIndex),
                PageRequest.of(page, size), total);
    }

    /**
     * 获取房间详情（已应用圈层三级拦截）。
     *
     * @return 遮罩或完整的 RoomResponse；{@code null} 表示触发第一级拦截，
     *         调用方应返回 404 伪装成房间不存在
     */
    @Transactional(readOnly = true)
    public RoomResponse getRoomByIdVisible(String roomId) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));
        return applyCircleFilterSingle(
                RoomResponse.fromEntity(room, micSeatRepository.countOccupiedSeats(roomId)));
    }

    /**
     * 要求房间对当前用户可见，否则抛异常。
     *
     * <p>P0-1：供麦位查询、上麦、加入房间、成员列表等敏感端点复用同一拦截口径。</p>
     * <ul>
     *   <li>第一级拦截（CIRCLE_ONLY + 圈外）→ 404，伪装成房间不存在</li>
     *   <li>第二级拦截（CIRCLE_MASK + 圈外）→ 返回遮罩 VO，accessible=false</li>
     *   <li>其余 → 完整 VO</li>
     * </ul>
     *
     * @return 遮罩或完整的 RoomResponse
     */
    @Transactional(readOnly = true)
    public RoomResponse requireRoomVisible(String roomId) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found: " + roomId));
        RoomResponse filtered = applyCircleFilterSingle(
                RoomResponse.fromEntity(room, micSeatRepository.countOccupiedSeats(roomId)));
        if (filtered == null) {
            // 404 而非 403：不暴露房间存在性。reason 用通用文案，避免把 roomId 泄漏到错误体
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Room not found");
        }
        return filtered;
    }

    /**
     * 获取用户创建的房间
     */
    @Transactional(readOnly = true)
    public List<RoomResponse> getUserRooms(Long userId) {
        return roomRepository.findByAnchorId(userId).stream()
                .map(RoomResponse::fromEntity)
                .collect(Collectors.toList());
    }

    /**
     * 开播
     */
    @Transactional
    public RoomResponse startLive(String roomId, User user) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        // 验证权限
        if (!room.getAnchor().getId().equals(user.getId())) {
            throw new RuntimeException("Only anchor can start live");
        }

        if (room.getStatus() == Room.RoomStatus.LIVE) {
            throw new RuntimeException("Room is already live");
        }

        room.setStatus(Room.RoomStatus.LIVE);
        room = roomRepository.save(room);

        // 通知房间用户
        webSocketService.notifyRoomUpdate(roomId, "LIVE_STARTED", null);

        log.info("Room {} started live by user {}", roomId, user.getUsername());
        return RoomResponse.fromEntity(room);
    }

    /**
     * 结束直播
     */
    @Transactional
    public RoomResponse stopLive(String roomId, User user) {
        Room room = roomRepository.findByRoomId(roomId)
                .orElseThrow(() -> new RuntimeException("Room not found"));

        if (!room.getAnchor().getId().equals(user.getId())) {
            throw new RuntimeException("Only anchor can stop live");
        }

        room.setStatus(Room.RoomStatus.ENDED);
        room = roomRepository.save(room);

        // 清空所有麦位
        micSeatService.clearAllSeats(roomId);

        // 使所有成员离线
        roomMemberService.offlineAllMembers(roomId);

        // 通知房间用户
        webSocketService.notifyRoomUpdate(roomId, "LIVE_ENDED", null);

        log.info("Room {} stopped live by user {}", roomId, user.getUsername());
        return RoomResponse.fromEntity(room);
    }

    /**
     * 获取指定圈的活跃直播间
     * <p>
     * 圈外用户 → 返回空列表（CIRCLE_ONLY 第一级拦截）
     * 圈内用户 → 返回圈内所有 LIVE 状态的房间
     * </p>
     */
    @Transactional(readOnly = true)
    public List<RoomResponse> getCircleRooms(String circleId, User user) {
        // 检查用户是否为圈成员
        boolean isMember = user != null
            && circleMemberRepository.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, user.getId());

        if (!isMember) {
            // 圈外用户 → 返回空，圈内房间不可见
            log.debug("非圈成员访问圈内房间列表: circleId={}, userId={}", circleId, user != null ? user.getId() : null);
            return List.of();
        }

        // 圈内用户 → 返回该圈所有 LIVE 房间
        return roomRepository.findByCircleIdAndStatus(circleId, Room.RoomStatus.LIVE)
                .stream()
                .map(room -> {
                    int occupiedSeats = micSeatRepository.countOccupiedSeats(room.getRoomId());
                    return RoomResponse.fromEntity(room, occupiedSeats);
                })
                .collect(Collectors.toList());
    }

    /**
     * 获取统计数据
     */
    @Transactional(readOnly = true)
    public RoomStatistics getStatistics() {
        return RoomStatistics.builder()
                .liveRoomCount(roomRepository.countLiveRooms())
                .totalViewers(roomRepository.sumLiveViewers())
                .build();
    }

    @lombok.Data
    @lombok.Builder
    public static class RoomStatistics {
        private long liveRoomCount;
        private long totalViewers;
    }

    // ============================================================
    // 圈层三级可见性过滤（唯一入口）
    // ============================================================

    /**
     * 对直播间列表应用圈层可见性过滤
     *
     * <p>规则：</p>
     * <ul>
     *   <li>PUBLIC / circleId 为 null → 所有人可见，完整 VO</li>
     *   <li>用户在圈内 → 完整 VO</li>
     *   <li>CIRCLE_MASK + 圈外用户 → 遮罩 VO（第二级）</li>
     *   <li>CIRCLE_ONLY + 圈外用户 → 直接过滤（第一级，不返回）</li>
     * </ul>
     *
     * <p>匿名（CircleContext 未初始化）→ 只看到 PUBLIC 房间，不泄漏任何圈内房间。</p>
     */
    public List<RoomResponse> applyCircleFilter(List<RoomResponse> rooms) {
        // 超管看全部
        if (CircleContext.isGlobal()) return rooms;
        // 被隔离的用户看不到任何内容
        if (CircleContext.isIsolated()) return Collections.emptyList();

        var myCircles = CircleContext.getMyCircles();
        List<RoomResponse> result = new ArrayList<>();

        for (RoomResponse r : rooms) {
            String cid = r.getCircleId();
            String vis = r.getVisibilityLevel();

            if (cid == null || "PUBLIC".equals(vis)) {
                result.add(r);
                continue;
            }

            if (myCircles.contains(cid)) {
                // 圈内：完整数据
                result.add(r);
                continue;
            }

            if ("CIRCLE_MASK".equals(vis)) {
                // 第二级拦截：遮罩处理
                result.add(maskRoom(r));
                continue;
            }
            // CIRCLE_ONLY + 圈外：直接不加入列表（第一级拦截）
        }
        return result;
    }

    /**
     * 对单个房间详情应用圈层拦截
     *
     * @return 脱敏后的 RoomResponse，如果需要第一级拦截则返回 null
     */
    public RoomResponse applyCircleFilterSingle(RoomResponse r) {
        if (CircleContext.isGlobal()) return r;
        // 被隔离的用户对任何圈内房间不可见
        if (CircleContext.isIsolated()) return null;

        String cid = r.getCircleId();
        String vis = r.getVisibilityLevel();

        if (cid == null || "PUBLIC".equals(vis)) return r;

        if (CircleContext.isInCircle(cid)) return r;

        if ("CIRCLE_MASK".equals(vis)) return maskRoom(r);

        // CIRCLE_ONLY + 圈外 → 返回 null，Controller 转成 404
        return null;
    }

    /**
     * 第三级拦截判断：加入房间时校验圈层
     *
     * @return "OK" 表示可以加入；"CIRCLE_RESTRICTED" 表示第二级拦截；"INVISIBLE" 表示第一级拦截
     */
    public String checkJoinCircle(Room room) {
        String cid = room.getCircleId();
        String vis = room.getVisibilityLevel();
        if (cid == null || "PUBLIC".equals(vis)) return "OK";
        if (CircleContext.isGlobal()) return "OK";
        if (CircleContext.isIsolated()) return "INVISIBLE";
        if (CircleContext.isInCircle(cid)) return "OK";
        if ("CIRCLE_ONLY".equals(vis)) return "INVISIBLE";
        return "CIRCLE_RESTRICTED";
    }

    /**
     * 遮罩处理：只保留"房间存在"这一层信息。
     *
     * <p>P0-1 修正（M6）：原先会带出 {@code circleId} 与 {@code visibilityLevel}，
     * 等于把圈的内部标识和可见性策略也暴露给圈外用户。现在只保留 id/roomId/name/
     * description/status，不暴露 circleId、visibilityLevel、anchor、在线人数、容量。</p>
     */
    private RoomResponse maskRoom(RoomResponse r) {
        return RoomResponse.builder()
            .id(r.getId())
            .roomId(r.getRoomId())
            .name("🔒 仅圈内可见")
            .description("该房间仅对特定圈内成员开放")
            .status(r.getStatus())
            .masked(true)
            .maskReason("CIRCLE_RESTRICTED")
            .accessible(false)
            // 故意不暴露：circleId / visibilityLevel / anchor / currentOnline /
            // occupiedSeats / maxSeats / coverImage / isPrivate / seats
            .build();
    }
}
