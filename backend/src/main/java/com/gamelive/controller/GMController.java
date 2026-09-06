package com.gamelive.controller;

import com.gamelive.dto.request.AppointGMRequest;
import com.gamelive.dto.request.RestrictUserRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.GMInfoResponse;
import com.gamelive.dto.response.RestrictionResponse;
import com.gamelive.dto.response.RoomMemberResponse;
import com.gamelive.entity.RoomGM;
import com.gamelive.entity.User;
import com.gamelive.entity.UserRestriction;
import com.gamelive.repository.UserRepository;
import com.gamelive.service.*;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.util.List;
import java.util.Map;

/**
 * GM管理控制器
 * 
 * 提供GM专用接口，普通人用户无法访问
 * 
 * @author Olive Team
 * @since V1.0
 */
@RestController
@RequestMapping("/api/gm")
@RequiredArgsConstructor
@Slf4j
public class GMController {

    private final GMLogService gmLogService;
    private final GMSecurityService gmSecurityService;
    private final RestrictionService restrictionService;
    private final RoomMemberService roomMemberService;
    private final UserRepository userRepository;

    // ==================== GM身份验证 ====================

    /**
     * 获取当前用户作为GM的所有房间
     */
    @GetMapping("/rooms")
    public ResponseEntity<ApiResponse<List<GMInfoResponse>>> getMyGMRooms(Authentication authentication) {
        User user = getCurrentUser(authentication);
        List<RoomGM> gms = gmSecurityService.getUserGMs(user);
        
        List<GMInfoResponse> responses = gms.stream()
                .filter(RoomGM::getEnabled)
                .map(GMInfoResponse::fromEntity)
                .toList();
        
        return ResponseEntity.ok(ApiResponse.success(responses));
    }

    /**
     * 检查用户是否是某房间的GM
     */
    @GetMapping("/check/{roomId}")
    public ResponseEntity<ApiResponse<Map<String, Object>>> checkGMStatus(
            Authentication authentication,
            @PathVariable String roomId) {
        
        User user = getCurrentUser(authentication);
        boolean isGM = gmSecurityService.isGM(roomId, user.getId());
        RoomGM gmInfo = gmSecurityService.getGMInfo(roomId, user.getId());
        
        return ResponseEntity.ok(ApiResponse.success(Map.of(
                "isGM", isGM,
                "gmType", gmInfo != null ? gmInfo.getGmType().name() : null
        )));
    }

    // ==================== GM管理功能 ====================

    /**
     * 获取房间所有GM列表（仅GM可访问）
     */
    @GetMapping("/{roomId}/gms")
    public ResponseEntity<ApiResponse<List<GMInfoResponse>>> getRoomGMs(
            Authentication authentication,
            @PathVariable String roomId) {
        
        User user = getCurrentUser(authentication);
        
        // 验证是GM或管理员
        if (user.getRole() != User.UserRole.ADMIN && !gmSecurityService.isGM(roomId, user.getId())) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        List<RoomGM> gms = gmLogService.getRoomGMs(roomId);
        List<GMInfoResponse> responses = gms.stream()
                .map(GMInfoResponse::fromEntity)
                .toList();
        
        return ResponseEntity.ok(ApiResponse.success(responses));
    }

    /**
     * 任命用户为GM（仅现有GM可访问）
     */
    @PostMapping("/{roomId}/appoint")
    public ResponseEntity<ApiResponse<GMInfoResponse>> appointGM(
            Authentication authentication,
            @PathVariable String roomId,
            @Valid @RequestBody AppointGMRequest request) {
        
        User operator = getCurrentUser(authentication);
        User targetUser = userRepository.findById(request.getTargetUserId())
                .orElseThrow(() -> new RuntimeException("Target user not found"));

        RoomGM gm = gmLogService.appointGM(
                roomId, targetUser, operator, 
                request.getPermissions(), request.getExpireTime());
        
        return ResponseEntity.ok(ApiResponse.success(GMInfoResponse.fromEntity(gm)));
    }

    /**
     * 撤销GM身份（仅现有GM可访问）
     */
    @DeleteMapping("/{roomId}/gm/{targetUserId}")
    public ResponseEntity<ApiResponse<Void>> revokeGM(
            Authentication authentication,
            @PathVariable String roomId,
            @PathVariable Long targetUserId) {
        
        User operator = getCurrentUser(authentication);
        gmLogService.revokeGM(roomId, targetUserId, operator);
        
        return ResponseEntity.ok(ApiResponse.success("GM status revoked", null));
    }

    // ==================== 用户管控功能 ====================

    /**
     * 踢出用户
     */
    @PostMapping("/{roomId}/kick/{targetUserId}")
    public ResponseEntity<ApiResponse<Void>> kickUser(
            Authentication authentication,
            @PathVariable String roomId,
            @PathVariable Long targetUserId,
            @RequestParam(required = false) String reason) {
        
        User operator = getCurrentUser(authentication);
        
        // 检查是否是GM
        if (!gmSecurityService.isGM(roomId, operator.getId())) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        roomMemberService.kickUser(roomId, targetUserId, operator.getId());
        
        return ResponseEntity.ok(ApiResponse.success("User has been kicked", null));
    }

    /**
     * 禁言用户
     */
    @PostMapping("/{roomId}/mute")
    public ResponseEntity<ApiResponse<RestrictionResponse>> muteUser(
            Authentication authentication,
            @PathVariable String roomId,
            @Valid @RequestBody RestrictUserRequest request) {
        
        User operator = getCurrentUser(authentication);
        RoomGM gm = gmSecurityService.getGMInfo(roomId, operator.getId());
        
        if (gm == null) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        UserRestriction restriction = restrictionService.addRestriction(
                roomId, request.getTargetUserId(), request, gm);
        
        return ResponseEntity.ok(ApiResponse.success(
                "User has been muted", RestrictionResponse.fromEntity(restriction)));
    }

    /**
     * 禁止用户送礼
     */
    @PostMapping("/{roomId}/ban-gift")
    public ResponseEntity<ApiResponse<RestrictionResponse>> banGift(
            Authentication authentication,
            @PathVariable String roomId,
            @Valid @RequestBody RestrictUserRequest request) {
        
        User operator = getCurrentUser(authentication);
        RoomGM gm = gmSecurityService.getGMInfo(roomId, operator.getId());
        
        if (gm == null) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        request.setRestrictionType(UserRestriction.RestrictionType.BAN_GIFT);
        UserRestriction restriction = restrictionService.addRestriction(
                roomId, request.getTargetUserId(), request, gm);
        
        return ResponseEntity.ok(ApiResponse.success(
                "Gift disabled for user", RestrictionResponse.fromEntity(restriction)));
    }

    /**
     * 禁止用户上麦
     */
    @PostMapping("/{roomId}/ban-mic")
    public ResponseEntity<ApiResponse<RestrictionResponse>> banMic(
            Authentication authentication,
            @PathVariable String roomId,
            @Valid @RequestBody RestrictUserRequest request) {
        
        User operator = getCurrentUser(authentication);
        RoomGM gm = gmSecurityService.getGMInfo(roomId, operator.getId());
        
        if (gm == null) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        request.setRestrictionType(UserRestriction.RestrictionType.BAN_MIC);
        UserRestriction restriction = restrictionService.addRestriction(
                roomId, request.getTargetUserId(), request, gm);
        
        return ResponseEntity.ok(ApiResponse.success(
                "Mic access disabled for user", RestrictionResponse.fromEntity(restriction)));
    }

    /**
     * 禁止用户进入
     */
    @PostMapping("/{roomId}/ban-enter")
    public ResponseEntity<ApiResponse<RestrictionResponse>> banEnter(
            Authentication authentication,
            @PathVariable String roomId,
            @Valid @RequestBody RestrictUserRequest request) {
        
        User operator = getCurrentUser(authentication);
        RoomGM gm = gmSecurityService.getGMInfo(roomId, operator.getId());
        
        if (gm == null) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        request.setRestrictionType(UserRestriction.RestrictionType.BAN_ENTER);
        UserRestriction restriction = restrictionService.addRestriction(
                roomId, request.getTargetUserId(), request, gm);
        
        return ResponseEntity.ok(ApiResponse.success(
                "Room access denied for user", RestrictionResponse.fromEntity(restriction)));
    }

    /**
     * 解除用户限制
     */
    @PostMapping("/{roomId}/lift/{restrictionId}")
    public ResponseEntity<ApiResponse<Void>> liftRestriction(
            Authentication authentication,
            @PathVariable String roomId,
            @PathVariable Long restrictionId) {
        
        User operator = getCurrentUser(authentication);
        restrictionService.liftRestriction(restrictionId, operator);
        
        return ResponseEntity.ok(ApiResponse.success("Restriction lifted", null));
    }

    // ==================== 查看功能 ====================

    /**
     * 查看房间所有成员（包括隐身成员）
     */
    @GetMapping("/{roomId}/members")
    public ResponseEntity<ApiResponse<List<RoomMemberResponse>>> getAllMembers(
            Authentication authentication,
            @PathVariable String roomId) {
        
        User user = getCurrentUser(authentication);
        List<RoomMemberResponse> members = roomMemberService.getAllMembers(roomId, user.getId());
        
        return ResponseEntity.ok(ApiResponse.success(members));
    }

    /**
     * 查看房间所有活跃限制
     */
    @GetMapping("/{roomId}/restrictions")
    public ResponseEntity<ApiResponse<List<RestrictionResponse>>> getRoomRestrictions(
            Authentication authentication,
            @PathVariable String roomId) {
        
        User user = getCurrentUser(authentication);
        
        // 验证是GM
        if (!gmSecurityService.isGM(roomId, user.getId())) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        List<UserRestriction> restrictions = restrictionService.getRoomRestrictions(roomId);
        List<RestrictionResponse> responses = restrictions.stream()
                .map(RestrictionResponse::fromEntity)
                .toList();
        
        return ResponseEntity.ok(ApiResponse.success(responses));
    }

    /**
     * 查看用户在房间的限制详情
     */
    @GetMapping("/{roomId}/user/{targetUserId}/restrictions")
    public ResponseEntity<ApiResponse<List<RestrictionResponse>>> getUserRestrictions(
            Authentication authentication,
            @PathVariable String roomId,
            @PathVariable Long targetUserId) {
        
        User user = getCurrentUser(authentication);
        
        // 验证是GM
        if (!gmSecurityService.isGM(roomId, user.getId())) {
            return ResponseEntity.status(403)
                    .body(ApiResponse.error("You are not a GM in this room"));
        }

        List<UserRestriction> restrictions = restrictionService.getActiveRestrictions(roomId, targetUserId);
        List<RestrictionResponse> responses = restrictions.stream()
                .map(RestrictionResponse::fromEntity)
                .toList();
        
        return ResponseEntity.ok(ApiResponse.success(responses));
    }

    // ==================== 辅助方法 ====================

    private User getCurrentUser(Authentication authentication) {
        return userRepository.findByUsername(authentication.getName())
                .orElseThrow(() -> new RuntimeException("User not found"));
    }
}
