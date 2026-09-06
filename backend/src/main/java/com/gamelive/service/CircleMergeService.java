package com.gamelive.service;

import com.gamelive.circle.CircleContext;
import com.gamelive.circle.CircleAwareBroadcaster;
import com.gamelive.entity.Circle;
import com.gamelive.entity.CircleFlowEvent;
import com.gamelive.entity.CircleMember;
import com.gamelive.repository.CircleFlowEventRepository;
import com.gamelive.repository.CircleRepository;
import com.gamelive.repository.CircleMemberRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * 圈合并/拆分/解散服务
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CircleMergeService {

    private final CircleRepository circleRepo;
    private final CircleMemberRepository circleMemberRepo;
    private final CircleFlowEventRepository flowEventRepo;
    private final CircleAwareBroadcaster broadcaster;

    // ============================================================
    // 圈合并
    // ============================================================

    /**
     * 将源圈合并到目标圈
     * 1. 源圈所有活跃成员加入目标圈
     * 2. 源圈标记 mergedInto 为目标圈 ID
     * 3. 源圈置为 inactive
     * 4. 记录合并事件
     */
    @Transactional
    public void mergeCircles(String sourceCircleId, String targetCircleId) {
        Circle source = circleRepo.findByCircleIdAndIsActiveTrue(sourceCircleId)
            .orElseThrow(() -> new RuntimeException("源圈不存在或已停用"));
        Circle target = circleRepo.findByCircleIdAndIsActiveTrue(targetCircleId)
            .orElseThrow(() -> new RuntimeException("目标圈不存在或已停用"));

        // 获取源圈所有活跃成员
        List<CircleMember> sourceMembers = circleMemberRepo.findByCircleIdAndIsActiveTrue(sourceCircleId);
        int addedCount = 0;

        for (CircleMember member : sourceMembers) {
            // 检查是否已在目标圈
            boolean alreadyInTarget = circleMemberRepo
                .existsByCircleIdAndUserIdAndIsActiveTrue(targetCircleId, member.getUserId());
            if (!alreadyInTarget) {
                // 加入目标圈
                CircleMember newMember = CircleMember.builder()
                    .circleId(targetCircleId)
                    .userId(member.getUserId())
                    .memberRole(member.getMemberRole())
                    .invitedBy(CircleContext.get().getUserId())
                    .build();
                circleMemberRepo.save(newMember);
                addedCount++;
            }
            // 软删除源圈成员记录
            circleMemberRepo.deactivate(sourceCircleId, member.getUserId());
        }

        // 标记源圈已合并
        source.setMergedInto(targetCircleId);
        source.setIsActive(false);
        circleRepo.save(source);

        // 记录合并事件
        saveFlowEvent("MERGE", sourceCircleId, targetCircleId,
            String.format("合并 %d 名成员到 %s", addedCount, target.getName()));

        log.info("圈 {} 已合并至 {}，迁移成员: {}", sourceCircleId, targetCircleId, addedCount);
    }

    // ============================================================
    // 圈拆分
    // ============================================================

    /**
     * 从圈拆分出部分成员形成新圈
     */
    @Transactional
    public Circle splitCircle(String sourceCircleId, String newCircleName, Set<Long> memberIds) {
        Circle source = circleRepo.findByCircleIdAndIsActiveTrue(sourceCircleId)
            .orElseThrow(() -> new RuntimeException("源圈不存在或已停用"));

        // 创建新圈
        Circle newCircle = Circle.builder()
            .circleId("CIR_" + UUID.randomUUID().toString().substring(0, 8).toUpperCase())
            .name(newCircleName)
            .description("从 " + source.getName() + " 拆分的新圈")
            .ownerId(CircleContext.get().getUserId())
            .circleType(source.getCircleType())
            .inviteMode(source.getInviteMode())
            .maxMembers(source.getMaxMembers())
            .build();
        circleRepo.save(newCircle);

        // 迁移成员
        int movedCount = 0;
        for (Long userId : memberIds) {
            boolean isMember = circleMemberRepo
                .existsByCircleIdAndUserIdAndIsActiveTrue(sourceCircleId, userId);
            if (isMember) {
                // 从源圈移除
                circleMemberRepo.deactivate(sourceCircleId, userId);
                // 加入新圈
                CircleMember newMember = CircleMember.builder()
                    .circleId(newCircle.getCircleId())
                    .userId(userId)
                    .memberRole(userId.equals(CircleContext.get().getUserId())
                            ? CircleMember.MemberRole.OWNER : CircleMember.MemberRole.MEMBER)
                    .invitedBy(CircleContext.get().getUserId())
                    .build();
                circleMemberRepo.save(newMember);
                movedCount++;
            }
        }

        // 记录拆分事件
        saveFlowEvent("SPLIT", sourceCircleId, newCircle.getCircleId(),
            String.format("拆分 %d 名成员到新圈 %s", movedCount, newCircleName));

        log.info("从 {} 拆出新圈 {}，迁移成员: {}", sourceCircleId, newCircle.getCircleId(), movedCount);
        return newCircle;
    }

    // ============================================================
    // 解散圈
    // ============================================================

    /**
     * 解散圈：所有成员退出，圈置为 inactive
     */
    @Transactional
    public void dissolveCircle(String circleId) {
        Circle circle = circleRepo.findByCircleIdAndIsActiveTrue(circleId)
            .orElseThrow(() -> new RuntimeException("圈不存在或已停用"));

        // 检查权限（仅圈主或超管可解散）
        Long currentUserId = CircleContext.get().getUserId();
        boolean isOwner = circle.getOwnerId().equals(currentUserId);
        boolean isGlobal = CircleContext.get().getVisibility() == com.gamelive.circle.UserVisibility.GLOBAL;
        if (!isOwner && !isGlobal) {
            throw new RuntimeException("只有圈主才能解散圈");
        }

        // 获取所有成员（用于批量退出）
        List<CircleMember> members = circleMemberRepo.findByCircleIdAndIsActiveTrue(circleId);

        // 所有成员退出
        for (CircleMember member : members) {
            circleMemberRepo.deactivate(circleId, member.getUserId());
        }

        // 圈置为 inactive
        circle.setIsActive(false);
        circleRepo.save(circle);

        // 记录解散事件
        saveFlowEvent("DISSOLVE", circleId, null,
            String.format("解散圈 %s，共 %d 名成员", circle.getName(), members.size()));

        // 通知所有在线成员
        for (CircleMember member : members) {
            broadcaster.forceCircleCheck(member.getUserId(), circleId);
        }

        log.info("圈 {} 已解散，影响 {} 名成员", circleId, members.size());
    }

    private void saveFlowEvent(String eventType, String sourceId, String targetId, String description) {
        CircleFlowEvent event = CircleFlowEvent.builder()
            .eventId("EVT_" + UUID.randomUUID().toString().substring(0, 12).toUpperCase())
            .eventType(eventType)
            .sourceCircleId(sourceId)
            .targetCircleId(targetId)
            .operatorId(CircleContext.get().getUserId())
            .description(description)
            .status("SUCCESS")
            .eventTime(LocalDateTime.now())
            .build();
        flowEventRepo.save(event);
    }
}
