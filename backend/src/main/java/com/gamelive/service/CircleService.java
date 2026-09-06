package com.gamelive.service;

import com.gamelive.circle.CircleContext;
import com.gamelive.circle.UserVisibility;
import com.gamelive.dto.request.ApplyCircleRequest;
import com.gamelive.dto.request.CreateCircleRequest;
import com.gamelive.dto.request.InviteMemberRequest;
import com.gamelive.dto.request.UpdateCircleRequest;
import com.gamelive.dto.response.CircleApplicationResponse;
import com.gamelive.dto.response.CircleMemberResponse;
import com.gamelive.dto.response.CircleResponse;
import com.gamelive.entity.Circle;
import com.gamelive.entity.CircleApplication;
import com.gamelive.entity.CircleMember;
import com.gamelive.entity.User;
import com.gamelive.repository.CircleApplicationRepository;
import com.gamelive.repository.CircleMemberRepository;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * 圈层核心业务服务
 *
 * <p>负责圈的 CRUD、成员管理、可见性过滤。</p>
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleService {

    private static final String USER_CIRCLES_KEY = "user:circles:";
    private static final String CIRCLE_MEMBERS_KEY = "circle:members:";
    private static final long   CACHE_TTL = 300L;

    private final CircleRepository            circleRepo;
    private final CircleMemberRepository      circleMemberRepo;
    private final CircleApplicationRepository applicationRepo;
    private final UserRepository              userRepo;
    private final RedisTemplate<String, Object> redis;
    private final CircleTierVisibilityService  tierVisibilityService;

    // ============================================================
    // 圈 CRUD
    // ============================================================

    /**
     * 创建圈
     */
    @Transactional
    public CircleResponse createCircle(CreateCircleRequest req) {
        Long userId = requireUserId();

        String circleId = "CIR_" + System.currentTimeMillis() + "_"
            + UUID.randomUUID().toString().substring(0, 6).toUpperCase();

        Circle circle = Circle.builder()
            .circleId(circleId)
            .name(req.getName())
            .description(req.getDescription())
            .ownerId(userId)
            .circleType(parseCircleType(req.getCircleType()))
            .inviteMode(parseInviteMode(req.getInviteMode()))
            .maxMembers(req.getMaxMembers() != null ? req.getMaxMembers() : 500)
            .avatar(req.getAvatar())
            .tags(req.getTags() != null ? req.getTags().toString() : null)
            .isActive(true)
            .build();

        circleRepo.save(circle);

        // 一人一圈约束：创建新圈前退出旧圈
        circleMemberRepo.deactivateAllByUserId(userId);

        // 创建者自动成为圈主成员（tier=99 最高层）
        CircleMember ownerMember = CircleMember.builder()
            .circleId(circleId)
            .userId(userId)
            .memberRole(CircleMember.MemberRole.OWNER)
            .tier(99)               // 圈主为最高层
            .isActive(true)
            .build();
        circleMemberRepo.save(ownerMember);

        // 更新 Redis 缓存
        addToCircleCache(userId, circleId);

        log.info("圈创建成功: {} by user {}", circleId, userId);
        return buildCircleResponse(circle, 1L, true, "OWNER");
    }

    /**
     * 更新圈设置（仅圈主/管理员）
     */
    @Transactional
    public CircleResponse updateCircle(String circleId, UpdateCircleRequest req) {
        Long userId = requireUserId();
        Circle circle = requireCircle(circleId);
        requireAdminRole(circleId, userId);

        if (req.getName() != null)       circle.setName(req.getName());
        if (req.getDescription() != null) circle.setDescription(req.getDescription());
        if (req.getCircleType() != null)  circle.setCircleType(parseCircleType(req.getCircleType()));
        if (req.getInviteMode() != null)  circle.setInviteMode(parseInviteMode(req.getInviteMode()));
        if (req.getMaxMembers() != null)  circle.setMaxMembers(req.getMaxMembers());
        if (req.getAvatar() != null)      circle.setAvatar(req.getAvatar());
        if (req.getTags() != null)        circle.setTags(req.getTags().toString());
        if (req.getCurrentInfoTier() != null) circle.setCurrentInfoTier(req.getCurrentInfoTier());

        circleRepo.save(circle);
        long memberCount = circleMemberRepo.countByCircleIdAndIsActiveTrue(circleId);
        return buildCircleResponse(circle, memberCount, true, getMemberRole(circleId, userId));
    }

    /**
     * 获取我加入的所有圈
     */
    public List<CircleResponse> getMyCircles() {
        Long userId = requireUserId();
        List<CircleMember> memberships = circleMemberRepo
            .findByCircleIdAndIsActiveTrue(null); // workaround: 查用户的

        // 改用 findActiveCircleIdsByUserId 再逐一查询
        var circleIds = circleMemberRepo.findActiveCircleIdsByUserId(userId);
        List<CircleResponse> result = new ArrayList<>();
        for (String cid : circleIds) {
            circleRepo.findByCircleIdAndIsActiveTrue(cid).ifPresent(c -> {
                long count = circleMemberRepo.countByCircleIdAndIsActiveTrue(cid);
                result.add(buildCircleResponse(c, count, true, getMemberRole(cid, userId)));
            });
        }
        return result;
    }

    /**
     * 获取圈详情
     */
    public CircleResponse getCircleDetail(String circleId) {
        Long userId = CircleContext.getUserId();
        Circle circle = requireCircle(circleId);
        long count = circleMemberRepo.countByCircleIdAndIsActiveTrue(circleId);
        boolean isMember = userId != null
            && circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, userId);
        String role = isMember ? getMemberRole(circleId, userId) : null;
        return buildCircleResponse(circle, count, isMember, role);
    }

    /**
     * 搜索/发现圈
     */
    public List<CircleResponse> searchCircles(String keyword, int page, int size) {
        Long userId = CircleContext.getUserId();
        var pageResult = circleRepo.searchByName(keyword, PageRequest.of(page, size));
        List<CircleResponse> result = new ArrayList<>();
        for (Circle c : pageResult.getContent()) {
            long count = circleMemberRepo.countByCircleIdAndIsActiveTrue(c.getCircleId());
            boolean isMember = userId != null
                && circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(c.getCircleId(), userId);
            result.add(buildCircleResponse(c, count, isMember,
                isMember ? getMemberRole(c.getCircleId(), userId) : null));
        }
        return result;
    }

    // ============================================================
    // 成员管理
    // ============================================================

    /**
     * 邀请用户加入圈
     */
    @Transactional
    public void inviteMember(String circleId, InviteMemberRequest req) {
        Long inviterId = requireUserId();
        requireAdminRole(circleId, inviterId);

        Long targetUserId = req.getUserId();
        if (circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, targetUserId)) {
            throw new IllegalStateException("用户已在圈内");
        }

        Circle circle = requireCircle(circleId);
        long current = circleMemberRepo.countByCircleIdAndIsActiveTrue(circleId);
        if (current >= circle.getMaxMembers()) {
            throw new IllegalStateException("圈成员数已达上限");
        }

        addMember(circleId, targetUserId, inviterId,
            "ADMIN".equals(req.getRole()) ? CircleMember.MemberRole.ADMIN : CircleMember.MemberRole.MEMBER);
        log.info("邀请用户 {} 加入圈 {}", targetUserId, circleId);
    }

    /**
     * 申请加入圈（APPLY 模式）
     */
    @Transactional
    public CircleApplicationResponse applyToJoin(String circleId, ApplyCircleRequest req) {
        Long applicantId = requireUserId();
        Circle circle = requireCircle(circleId);

        if (Circle.InviteMode.OPEN == circle.getInviteMode()) {
            // 开放圈：直接加入
            addMember(circleId, applicantId, null, CircleMember.MemberRole.MEMBER);
            return CircleApplicationResponse.builder()
                .circleId(circleId)
                .applicantId(applicantId)
                .status("APPROVED")
                .createTime(LocalDateTime.now())
                .build();
        }

        if (applicationRepo.existsByCircleIdAndApplicantIdAndStatus(
                circleId, applicantId, CircleApplication.ApplicationStatus.PENDING)) {
            throw new IllegalStateException("已有待审核的申请");
        }

        CircleApplication app = CircleApplication.builder()
            .applicationId("APP_" + UUID.randomUUID().toString().replace("-", "").substring(0, 16).toUpperCase())
            .circleId(circleId)
            .applicantId(applicantId)
            .message(req.getMessage())
            .status(CircleApplication.ApplicationStatus.PENDING)
            .build();
        applicationRepo.save(app);

        User applicant = userRepo.findById(applicantId).orElse(null);
        return CircleApplicationResponse.builder()
            .applicationId(app.getApplicationId())
            .circleId(circleId)
            .circleName(circle.getName())
            .applicantId(applicantId)
            .applicantNickname(applicant != null ? applicant.getNickname() : null)
            .applicantAvatar(applicant != null ? applicant.getAvatar() : null)
            .message(req.getMessage())
            .status("PENDING")
            .createTime(app.getCreateTime())
            .build();
    }

    /**
     * 审批加入申请
     */
    @Transactional
    public void approveApplication(String circleId, String applicationId, boolean approve) {
        Long reviewerId = requireUserId();
        requireAdminRole(circleId, reviewerId);

        CircleApplication app = applicationRepo.findByApplicationId(applicationId)
            .orElseThrow(() -> new RuntimeException("申请不存在"));

        app.setStatus(approve
            ? CircleApplication.ApplicationStatus.APPROVED
            : CircleApplication.ApplicationStatus.REJECTED);
        app.setReviewedBy(reviewerId);
        app.setReviewTime(LocalDateTime.now());
        applicationRepo.save(app);

        if (approve) {
            addMember(circleId, app.getApplicantId(), null, CircleMember.MemberRole.MEMBER);
        }
    }

    /**
     * 移出成员（圈主/管理员操作）
     */
    @Transactional
    public void removeMember(String circleId, Long targetUserId) {
        Long operatorId = requireUserId();
        requireAdminRole(circleId, operatorId);

        // 不能移除圈主
        Optional<CircleMember> targetMember = circleMemberRepo
            .findByCircleIdAndUserId(circleId, targetUserId);
        if (targetMember.isPresent()
                && targetMember.get().getMemberRole() == CircleMember.MemberRole.OWNER) {
            throw new IllegalStateException("不能移除圈主");
        }

        circleMemberRepo.deactivate(circleId, targetUserId);
        removeFromCircleCache(targetUserId, circleId);
        log.info("用户 {} 被移出圈 {}", targetUserId, circleId);
    }

    /**
     * 退出圈（自行退出）
     */
    @Transactional
    public void leaveCircle(String circleId) {
        Long userId = requireUserId();
        Optional<CircleMember> member = circleMemberRepo
            .findByCircleIdAndUserId(circleId, userId);
        if (member.isEmpty() || !member.get().getIsActive()) {
            throw new IllegalStateException("你不在该圈内");
        }
        if (member.get().getMemberRole() == CircleMember.MemberRole.OWNER) {
            throw new IllegalStateException("圈主不能直接退出，请先转让圈主");
        }
        circleMemberRepo.deactivate(circleId, userId);
        removeFromCircleCache(userId, circleId);
    }

    /**
     * 转让圈主
     */
    @Transactional
    public void transferOwnership(String circleId, Long newOwnerId) {
        Long currentOwnerId = requireUserId();
        Circle circle = requireCircle(circleId);
        if (!circle.getOwnerId().equals(currentOwnerId)) {
            throw new SecurityException("只有圈主可以转让");
        }

        // 新圈主必须已经是成员
        if (!circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, newOwnerId)) {
            throw new IllegalStateException("新圈主必须已是圈成员");
        }

        // 降级原圈主
        circleMemberRepo.findByCircleIdAndUserId(circleId, currentOwnerId).ifPresent(m -> {
            m.setMemberRole(CircleMember.MemberRole.MEMBER);
            circleMemberRepo.save(m);
        });

        // 提升新圈主
        circleMemberRepo.findByCircleIdAndUserId(circleId, newOwnerId).ifPresent(m -> {
            m.setMemberRole(CircleMember.MemberRole.OWNER);
            circleMemberRepo.save(m);
        });

        circle.setOwnerId(newOwnerId);
        circleRepo.save(circle);
    }

    /**
     * 获取圈成员列表（按圈层可见性过滤）
     */
    public List<CircleMemberResponse> getMembers(String circleId) {
        Long viewerId = requireUserId();
        requireCircleMember(circleId, viewerId);
        List<CircleMember> members = circleMemberRepo.findByCircleIdAndIsActiveTrue(circleId);
        return tierVisibilityService.filterVisibleMembers(circleId, members, viewerId);
    }

    /**
     * 获取待审核申请列表
     */
    public List<CircleApplicationResponse> getPendingApplications(String circleId, int page, int size) {
        requireAdminRole(circleId, requireUserId());
        var apps = applicationRepo.findByCircleIdAndStatus(
            circleId,
            CircleApplication.ApplicationStatus.PENDING,
            PageRequest.of(page, size));

        List<CircleApplicationResponse> result = new ArrayList<>();
        for (CircleApplication app : apps.getContent()) {
            User applicant = userRepo.findById(app.getApplicantId()).orElse(null);
            result.add(CircleApplicationResponse.builder()
                .applicationId(app.getApplicationId())
                .circleId(circleId)
                .applicantId(app.getApplicantId())
                .applicantNickname(applicant != null ? applicant.getNickname() : null)
                .applicantAvatar(applicant != null ? applicant.getAvatar() : null)
                .message(app.getMessage())
                .status(app.getStatus().name())
                .createTime(app.getCreateTime())
                .build());
        }
        return result;
    }

    // ============================================================
    // 可见性帮助方法（供 RoomService / ForumService 调用）
    // ============================================================

    /**
     * 判断当前用户是否可以完整查看该圈的内容
     */
    public boolean canViewCircleFull(String circleId) {
        if (circleId == null) return true;  // 无圈归属 = 公开
        return CircleContext.isInCircle(circleId);
    }

    /**
     * 判断对应内容是否完全不可见（第一级）
     */
    public boolean isInvisible(String circleId, String visibilityLevel) {
        if (circleId == null || "PUBLIC".equals(visibilityLevel)) return false;
        if (CircleContext.isGlobal()) return false;
        if (CircleContext.isIsolated()) return true;
        // CIRCLE_ONLY：圈外不可见
        return "CIRCLE_ONLY".equals(visibilityLevel)
            && !CircleContext.isInCircle(circleId);
    }

    /**
     * 判断对应内容是否为遮罩可见（第二级）
     */
    public boolean isMasked(String circleId, String visibilityLevel) {
        if (circleId == null || "PUBLIC".equals(visibilityLevel)) return false;
        if (CircleContext.isGlobal()) return false;
        // CIRCLE_MASK + 圈外用户
        return "CIRCLE_MASK".equals(visibilityLevel)
            && !CircleContext.isInCircle(circleId);
    }

    // ============================================================
    // 私有工具方法
    // ============================================================

    private Long requireUserId() {
        Long userId = CircleContext.getUserId();
        if (userId == null) {
            // CircleContext 未初始化时从 SecurityContext fallback
            var auth = org.springframework.security.core.context.SecurityContextHolder
                .getContext().getAuthentication();
            if (auth != null && auth.isAuthenticated()
                    && !"anonymousUser".equals(auth.getPrincipal())) {
                return userRepo.findByUsername(auth.getName())
                    .map(User::getId)
                    .orElseThrow(() -> new SecurityException("用户不存在"));
            }
            throw new SecurityException("需要登录");
        }
        return userId;
    }

    private Circle requireCircle(String circleId) {
        return circleRepo.findByCircleIdAndIsActiveTrue(circleId)
            .orElseThrow(() -> new RuntimeException("圈不存在"));
    }

    private void requireAdminRole(String circleId, Long userId) {
        CircleMember member = circleMemberRepo.findByCircleIdAndUserId(circleId, userId)
            .orElseThrow(() -> new SecurityException("你不在该圈内"));
        if (!member.getIsActive()) throw new SecurityException("你不在该圈内");
        if (member.getMemberRole() == CircleMember.MemberRole.MEMBER) {
            throw new SecurityException("需要管理员或圈主权限");
        }
    }

    private void requireCircleMember(String circleId, Long userId) {
        if (!circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, userId)) {
            throw new SecurityException("仅圈内成员可访问");
        }
    }

    public String getMemberRole(String circleId, Long userId) {
        if (userId == null) return null;
        return circleMemberRepo.findByCircleIdAndUserId(circleId, userId)
            .filter(CircleMember::getIsActive)
            .map(m -> m.getMemberRole().name())
            .orElse(null);
    }

    private void addMember(String circleId, Long userId, Long invitedBy,
                           CircleMember.MemberRole role) {
        // 一人一圈约束：用户加入新圈前必须退出旧圈
        // 一个用户有且只有一个圈，不存在同时在两个圈的情况
        circleMemberRepo.deactivateAllByUserId(userId);

        // 检查是否曾经存在记录（软删除）
        Optional<CircleMember> existing = circleMemberRepo
            .findByCircleIdAndUserId(circleId, userId);
        if (existing.isPresent()) {
            circleMemberRepo.activate(circleId, userId);
            existing.get().setMemberRole(role);
            circleMemberRepo.save(existing.get());
        } else {
            // 新成员默认 tier=1；ADMIN 角色 tier=50
            Integer initTier = (role == CircleMember.MemberRole.ADMIN) ? 50 : 1;
            CircleMember member = CircleMember.builder()
                .circleId(circleId)
                .userId(userId)
                .memberRole(role)
                .tier(initTier)
                .invitedBy(invitedBy)
                .isActive(true)
                .build();
            circleMemberRepo.save(member);
        }
        addToCircleCache(userId, circleId);
    }

    private void addToCircleCache(Long userId, String circleId) {
        String key = USER_CIRCLES_KEY + userId;
        redis.opsForSet().add(key, circleId);
        redis.expire(key, Duration.ofSeconds(CACHE_TTL));

        String ck = CIRCLE_MEMBERS_KEY + circleId;
        redis.opsForSet().add(ck, userId.toString());
        redis.expire(ck, Duration.ofSeconds(CACHE_TTL));
    }

    private void removeFromCircleCache(Long userId, String circleId) {
        redis.opsForSet().remove(USER_CIRCLES_KEY + userId, circleId);
        redis.opsForSet().remove(CIRCLE_MEMBERS_KEY + circleId, userId.toString());
    }

    private CircleResponse buildCircleResponse(Circle c, long memberCount,
                                                boolean isMember, String role) {
        String ownerName = userRepo.findById(c.getOwnerId())
            .map(User::getNickname).orElse(null);
        CircleResponse resp = CircleResponse.fromEntity(c, memberCount, isMember, role, ownerName);
        // 填充当前用户的圈层等级
        if (isMember && CircleContext.getUserId() != null) {
            resp.setUserTier(tierVisibilityService.getUserTier(c.getCircleId(), CircleContext.getUserId()));
        }
        return resp;
    }

    private Circle.CircleType parseCircleType(String val) {
        if (val == null) return Circle.CircleType.PRIVATE;
        try { return Circle.CircleType.valueOf(val); }
        catch (IllegalArgumentException e) { return Circle.CircleType.PRIVATE; }
    }

    private Circle.InviteMode parseInviteMode(String val) {
        if (val == null) return Circle.InviteMode.INVITE_ONLY;
        try { return Circle.InviteMode.valueOf(val); }
        catch (IllegalArgumentException e) { return Circle.InviteMode.INVITE_ONLY; }
    }

    // ============================================================
    // 查询辅助方法（供 CircleController.buildCircleResponse 使用）
    // ============================================================

    /**
     * 获取圈成员数
     */
    public long getMemberCount(String circleId) {
        return circleMemberRepo.countByCircleIdAndIsActiveTrue(circleId);
    }

    /**
     * 检查用户是否为圈成员
     */
    public boolean isMember(String circleId, Long userId) {
        if (userId == null) return false;
        return circleMemberRepo.existsByCircleIdAndUserIdAndIsActiveTrue(circleId, userId);
    }

    /**
     * 设置成员圈层等级（圈主/管理员操作）
     */
    @Transactional
    public void setMemberTier(String circleId, Long targetUserId, Integer tier) {
        Long operatorId = requireUserId();
        requireAdminRole(circleId, operatorId);
        tierVisibilityService.setMemberTier(circleId, operatorId, targetUserId, tier);
    }

    /**
     * 获取自己在圈中的层等级
     */
    public Integer getMyTier(String circleId) {
        Long userId = requireUserId();
        return tierVisibilityService.getUserTier(circleId, userId);
    }

    /**
     * 获取圈主名称
     */
    public String getOwnerName(Long ownerId) {
        if (ownerId == null) return "";
        return userRepo.findById(ownerId)
            .map(User::getNickname)
            .orElse("");
    }
}
