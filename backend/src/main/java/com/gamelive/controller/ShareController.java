package com.gamelive.controller;

import com.gamelive.circle.CircleContext;
import com.gamelive.service.CircleVisibilityService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 分享链接控制器
 * 圈外用户访问分享链接时执行三级拦截
 */
@RestController
@RequestMapping("/api/share")
@RequiredArgsConstructor
@Slf4j
public class ShareController {

    private final CircleVisibilityService visibilityService;

    /**
     * 通过分享链接访问内容
     */
    @GetMapping("/{type}/{contentId}")
    public ResponseEntity<?> accessSharedContent(
            @PathVariable String type,
            @PathVariable String contentId) {

        // 获取内容所属圈
        String circleId = getContentCircle(type, contentId);
        if (circleId == null) {
            // 公开内容，直接放行
            return ResponseEntity.ok(Map.of(
                "code", 200,
                "accessible", true,
                "type", type,
                "contentId", contentId
            ));
        }

        boolean inCircle = CircleContext.isInCircle(circleId);

        if (inCircle) {
            // 圈内用户：完整内容
            return ResponseEntity.ok(Map.of(
                "code", 200,
                "accessible", true,
                "type", type,
                "contentId", contentId
            ));
        }

        // 圈外用户：根据可见性级别处理
        String visLevel = getVisibilityLevel(type, contentId);

        if ("CIRCLE_ONLY".equals(visLevel)) {
            // 第一级拦截：返回"内容不存在"
            return ResponseEntity.status(404).body(Map.of(
                "code", 404,
                "message", "内容不存在或已被删除"
            ));
        }

        if ("CIRCLE_MASK".equals(visLevel)) {
            // 第二级拦截：可感知但不可查看
            // P0-1（M6）：不返回 circleId —— 圈的内部标识是敏感信息，
            // 暴露给圈外用户可用于探测圈存在性与定向探测圈归属
            return ResponseEntity.ok(Map.of(
                "code", 200,
                "accessible", false,
                "masked", true,
                "title", "🔒 仅圈内成员可查看",
                "description", "该内容仅对特定圈内成员开放",
                "applyJoinCircle", true
            ));
        }

        // PUBLIC 兜底
        return ResponseEntity.ok(Map.of(
            "code", 200,
            "accessible", true,
            "type", type,
            "contentId", contentId
        ));
    }

    /**
     * 获取内容所属圈
     */
    private String getContentCircle(String type, String contentId) {
        if ("room".equals(type)) {
            return visibilityService.getRoomCircle(contentId);
        } else if ("post".equals(type)) {
            return visibilityService.getPostCircle(contentId);
        }
        return null;
    }

    /**
     * 获取内容的可见性级别
     */
    private String getVisibilityLevel(String type, String contentId) {
        if ("room".equals(type)) {
            return visibilityService.getRoomVisibilityLevel(contentId);
        } else if ("post".equals(type)) {
            return visibilityService.getPostVisibility(contentId);
        }
        return "PUBLIC";
    }
}
