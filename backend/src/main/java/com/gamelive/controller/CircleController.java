package com.gamelive.controller;

import com.gamelive.dto.request.*;
import com.gamelive.dto.response.*;
import com.gamelive.entity.Circle;
import com.gamelive.entity.CircleFlowEvent;
import com.gamelive.service.CircleService;
import com.gamelive.service.CircleRecommendationService;
import com.gamelive.service.CircleMergeService;
import com.gamelive.service.CircleHealthService;
import com.gamelive.service.CircleFlowEffectService;
import com.gamelive.service.CircleMigrationService;
import com.gamelive.service.CircleVitalityService;
import com.gamelive.circle.CircleContext;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 圈管理控制器
 *
 * <p>所有路径均在 {@code /api/circles} 下，由 CircleInterceptor 自动注入圈上下文。</p>
 */
@RestController
@RequestMapping("/api/circles")
@RequiredArgsConstructor
public class CircleController {

    private final CircleService circleService;
    private final CircleRecommendationService recommendationService;
    private final CircleMergeService mergeService;
    private final CircleHealthService healthService;
    private final CircleFlowEffectService flowEffectService;
    private final CircleMigrationService migrationService;
    private final CircleVitalityService vitalityService;

    // ============================================================
    // 圈 CRUD
    // ============================================================

    /** 创建圈 */
    @PostMapping
    public ResponseEntity<ApiResponse<CircleResponse>> createCircle(
            @Valid @RequestBody CreateCircleRequest req) {
        return ResponseEntity.ok(ApiResponse.success(circleService.createCircle(req)));
    }

    /** 获取我加入的圈列表 */
    @GetMapping("/mine")
    public ResponseEntity<ApiResponse<List<CircleResponse>>> getMyCircles() {
        return ResponseEntity.ok(ApiResponse.success(circleService.getMyCircles()));
    }

    /** 搜索/发现圈 */
    @GetMapping("/discover")
    public ResponseEntity<ApiResponse<List<CircleResponse>>> discover(
            @RequestParam(defaultValue = "") String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ResponseEntity.ok(ApiResponse.success(
            circleService.searchCircles(keyword, page, size)));
    }

    /** 获取圈详情 */
    @GetMapping("/{circleId}")
    public ResponseEntity<ApiResponse<CircleResponse>> getDetail(
            @PathVariable String circleId) {
        return ResponseEntity.ok(ApiResponse.success(circleService.getCircleDetail(circleId)));
    }

    /** 更新圈设置 */
    @PutMapping("/{circleId}")
    public ResponseEntity<ApiResponse<CircleResponse>> update(
            @PathVariable String circleId,
            @RequestBody UpdateCircleRequest req) {
        return ResponseEntity.ok(ApiResponse.success(circleService.updateCircle(circleId, req)));
    }

    // ============================================================
    // 成员管理
    // ============================================================

    /** 获取圈成员列表 */
    @GetMapping("/{circleId}/members")
    public ResponseEntity<ApiResponse<List<CircleMemberResponse>>> getMembers(
            @PathVariable String circleId) {
        return ResponseEntity.ok(ApiResponse.success(circleService.getMembers(circleId)));
    }

    /** 邀请用户加入圈 */
    @PostMapping("/{circleId}/invite")
    public ResponseEntity<ApiResponse<Void>> invite(
            @PathVariable String circleId,
            @Valid @RequestBody InviteMemberRequest req) {
        circleService.inviteMember(circleId, req);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 申请加入圈 */
    @PostMapping("/{circleId}/apply")
    public ResponseEntity<ApiResponse<CircleApplicationResponse>> apply(
            @PathVariable String circleId,
            @RequestBody ApplyCircleRequest req) {
        return ResponseEntity.ok(ApiResponse.success(
            circleService.applyToJoin(circleId, req)));
    }

    /** 获取待审核申请列表（圈主/管理员） */
    @GetMapping("/{circleId}/applications")
    public ResponseEntity<ApiResponse<List<CircleApplicationResponse>>> getApplications(
            @PathVariable String circleId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ResponseEntity.ok(ApiResponse.success(
            circleService.getPendingApplications(circleId, page, size)));
    }

    /** 同意/拒绝申请 */
    @PostMapping("/{circleId}/applications/{appId}")
    public ResponseEntity<ApiResponse<Void>> reviewApplication(
            @PathVariable String circleId,
            @PathVariable String appId,
            @RequestParam boolean approve) {
        circleService.approveApplication(circleId, appId, approve);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 移出成员 */
    @DeleteMapping("/{circleId}/members/{userId}")
    public ResponseEntity<ApiResponse<Void>> removeMember(
            @PathVariable String circleId,
            @PathVariable Long userId) {
        circleService.removeMember(circleId, userId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 退出圈 */
    @PostMapping("/{circleId}/leave")
    public ResponseEntity<ApiResponse<Void>> leave(@PathVariable String circleId) {
        circleService.leaveCircle(circleId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 转让圈主 */
    @PostMapping("/{circleId}/transfer")
    public ResponseEntity<ApiResponse<Void>> transfer(
            @PathVariable String circleId,
            @RequestParam Long newOwnerId) {
        circleService.transferOwnership(circleId, newOwnerId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    // ============================================================
    // 圈层管理（V8 - 累加可见权限）
    // ============================================================

    /** 获取自己的层等级 */
    @GetMapping("/{circleId}/my-tier")
    public ResponseEntity<ApiResponse<Integer>> getMyTier(
            @PathVariable String circleId) {
        return ResponseEntity.ok(ApiResponse.success(circleService.getMyTier(circleId)));
    }

    /** 设置成员圈层等级（圈主/管理员操作） */
    @PutMapping("/{circleId}/members/{userId}/tier")
    public ResponseEntity<ApiResponse<Void>> setMemberTier(
            @PathVariable String circleId,
            @PathVariable Long userId,
            @RequestBody com.gamelive.dto.request.SetMemberTierRequest req) {
        circleService.setMemberTier(circleId, userId, req.getTier());
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    // ============================================================
    // 推荐与健康度（V6）
    // ============================================================

    /** 获取推荐圈列表 */
    @GetMapping("/recommend")
    public ResponseEntity<ApiResponse<List<CircleResponse>>> recommend(
            @RequestParam(defaultValue = "10") int limit) {
        // 必须用 getUserId()：get() 在未登录/上下文未初始化时返回 null，直接链式调用会 500
        Long userId = CircleContext.getUserId();
        List<CircleResponse> circles = recommendationService.recommendCircles(userId, limit)
            .stream()
            .map(c -> buildCircleResponse(c))
            .toList();
        return ResponseEntity.ok(ApiResponse.success(circles));
    }

    // ============================================================
    // 圈合并/拆分/解散（V6）
    // ============================================================

    /** 合并圈（需要圈主权限） */
    @PostMapping("/{circleId}/merge")
    public ResponseEntity<ApiResponse<Void>> merge(
            @PathVariable String circleId,
            @RequestParam String targetCircleId) {
        mergeService.mergeCircles(circleId, targetCircleId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 拆分圈（需要圈主权限） */
    @PostMapping("/{circleId}/split")
    public ResponseEntity<ApiResponse<CircleResponse>> split(
            @PathVariable String circleId,
            @RequestParam String name,
            @RequestBody Set<Long> memberIds) {
        Circle circle = mergeService.splitCircle(circleId, name, memberIds);
        return ResponseEntity.ok(ApiResponse.success(buildCircleResponse(circle)));
    }

    /** 解散圈（需要圈主权限） */
    @DeleteMapping("/{circleId}")
    public ResponseEntity<ApiResponse<Void>> dissolve(@PathVariable String circleId) {
        mergeService.dissolveCircle(circleId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 手动触发圈健康度计算 */
    @PostMapping("/{circleId}/health/calculate")
    public ResponseEntity<ApiResponse<Void>> calculateHealth(@PathVariable String circleId) {
        healthService.calculateHealthMetrics(circleId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 获取圈健康度 */
    @GetMapping("/{circleId}/health")
    public ResponseEntity<ApiResponse<Object>> getHealth(@PathVariable String circleId) {
        var metric = healthService.calculateHealthMetrics(circleId);
        return ResponseEntity.ok(ApiResponse.success(metric));
    }

    // ============================================================
    // 流动事件管理（V7 - 风险防护 + 流动性）
    // ============================================================

    /** 获取圈流动事件记录 */
    @GetMapping("/{circleId}/flow-events")
    public ResponseEntity<ApiResponse<List<CircleFlowEvent>>> getFlowEvents(
            @PathVariable String circleId) {
        return ResponseEntity.ok(ApiResponse.success(
            flowEffectService.getFlowEvents(circleId)));
    }

    /** 批量迁移用户 */
    @PostMapping("/{circleId}/migrate")
    public ResponseEntity<ApiResponse<Void>> migrateUsers(
            @PathVariable String circleId,
            @RequestParam String targetCircleId,
            @RequestBody Set<Long> userIds,
            @RequestParam(defaultValue = "false") boolean keepInSource) {
        migrationService.migrateUsers(circleId, targetCircleId, userIds, keepInSource);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 手动注入推荐用户 */
    @PostMapping("/{circleId}/inject")
    public ResponseEntity<ApiResponse<Void>> injectUsers(
            @PathVariable String circleId,
            @RequestParam(defaultValue = "10") int count) {
        vitalityService.injectRecommendations(circleId, count);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    /** 全链路圈变动处理 */
    @PostMapping("/{circleId}/process-change")
    public ResponseEntity<ApiResponse<Void>> processCircleChange(
            @PathVariable String circleId,
            @RequestParam Long userId,
            @RequestParam String action) {
        Set<String> added = "join".equals(action)
            ? Set.of(circleId) : Set.of();
        Set<String> removed = "leave".equals(action)
            ? Set.of(circleId) : Set.of();
        flowEffectService.processCircleChangeEffects(userId, added, removed, action);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    // ============================================================
    // 辅助方法
    // ============================================================

    private CircleResponse buildCircleResponse(Circle c) {
        long memberCount = circleService.getMemberCount(c.getCircleId());
        // 用 getUserId() 而非 get().getUserId()：匿名请求时 get() 为 null，会 NPE
        Long viewerId = CircleContext.getUserId();
        boolean isMember = circleService.isMember(c.getCircleId(), viewerId);
        String role = circleService.getMemberRole(c.getCircleId(), viewerId);
        String ownerName = circleService.getOwnerName(c.getOwnerId());
        return CircleResponse.fromEntity(c, memberCount, isMember, role, ownerName);
    }
}
