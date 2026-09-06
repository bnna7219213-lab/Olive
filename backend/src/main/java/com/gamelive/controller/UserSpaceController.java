package com.gamelive.controller;

import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.UserSpaceResponse;
import com.gamelive.dto.response.ForumPostResponse;
import com.gamelive.service.UserSpaceService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/user/space")
@RequiredArgsConstructor
public class UserSpaceController {

    private final UserSpaceService userSpaceService;

    /**
     * 获取用户空间信息
     */
    @GetMapping("/{userId}")
    public ApiResponse<UserSpaceResponse> getUserSpace(
            @PathVariable String userId,
            HttpServletRequest request) {
        String currentUserId = (String) request.getAttribute("userId");
        UserSpaceResponse space = userSpaceService.getUserSpace(userId, currentUserId);
        return ApiResponse.success(space);
    }

    /**
     * 获取用户的帖子列表
     */
    @GetMapping("/{userId}/posts")
    public ApiResponse<Map<String, Object>> getUserPosts(
            @PathVariable String userId,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int pageSize) {
        List<ForumPostResponse> posts = userSpaceService.getUserPosts(userId, page, pageSize);
        return ApiResponse.success(Map.of("list", posts, "page", page, "pageSize", pageSize));
    }

    /**
     * 获取用户的直播历史
     */
    @GetMapping("/{userId}/lives")
    public ApiResponse<Map<String, Object>> getUserLiveHistory(
            @PathVariable String userId,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int pageSize) {
        List<UserSpaceResponse.LiveStatusResponse> lives = userSpaceService.getUserLiveHistory(userId, page, pageSize);
        return ApiResponse.success(Map.of("list", lives, "page", page, "pageSize", pageSize));
    }

    /**
     * 关注用户
     */
    @PostMapping("/follow/{userId}")
    public ApiResponse<Boolean> followUser(
            @PathVariable String userId,
            HttpServletRequest request) {
        String currentUserId = (String) request.getAttribute("userId");
        boolean result = userSpaceService.followUser(currentUserId, userId);
        return ApiResponse.success(result);
    }

    /**
     * 取消关注
     */
    @DeleteMapping("/follow/{userId}")
    public ApiResponse<Boolean> unfollowUser(
            @PathVariable String userId,
            HttpServletRequest request) {
        String currentUserId = (String) request.getAttribute("userId");
        boolean result = userSpaceService.unfollowUser(currentUserId, userId);
        return ApiResponse.success(result);
    }
}
