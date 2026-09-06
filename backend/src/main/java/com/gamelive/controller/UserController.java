package com.gamelive.controller;

import com.gamelive.dto.request.ChangePasswordRequest;
import com.gamelive.dto.request.UpdateProfileRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.dto.response.CoinHistoryResponse;
import com.gamelive.dto.response.UserProfileResponse;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.UserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

/**
 * 用户控制器 - 处理用户资料相关请求
 */
@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;
    private final CustomUserDetailsService userDetailsService;

    /**
     * 获取当前用户资料
     */
    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserProfileResponse>> getCurrentProfile(
            Authentication authentication) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        UserProfileResponse profile = userService.getCurrentProfile(user.getId());

        return ResponseEntity.ok(ApiResponse.success(profile));
    }

    /**
     * 获取指定用户资料
     */
    @GetMapping("/{userId}")
    public ResponseEntity<ApiResponse<UserProfileResponse>> getUserProfile(
            Authentication authentication,
            @PathVariable Long userId) {

        User currentUser = userDetailsService.loadUserEntityByUsername(authentication.getName());
        UserProfileResponse profile = userService.getUserProfile(userId, currentUser.getId());

        return ResponseEntity.ok(ApiResponse.success(profile));
    }

    /**
     * 更新个人资料
     */
    @PutMapping("/profile")
    public ResponseEntity<ApiResponse<UserProfileResponse>> updateProfile(
            Authentication authentication,
            @Valid @RequestBody UpdateProfileRequest request) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        UserProfileResponse profile = userService.updateProfile(user.getId(), request);

        return ResponseEntity.ok(ApiResponse.success("资料更新成功", profile));
    }

    /**
     * 上传头像
     */
    @PostMapping("/avatar")
    public ResponseEntity<ApiResponse<String>> uploadAvatar(
            Authentication authentication,
            @RequestParam("file") MultipartFile file) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        try {
            String avatarUrl = userService.uploadAvatar(user.getId(), file);
            return ResponseEntity.ok(ApiResponse.success("头像上传成功", avatarUrl));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 修改密码
     */
    @PutMapping("/password")
    public ResponseEntity<ApiResponse<Void>> changePassword(
            Authentication authentication,
            @Valid @RequestBody ChangePasswordRequest request) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());

        try {
            userService.changePassword(user.getId(), request);
            return ResponseEntity.ok(ApiResponse.success("密码修改成功", null));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 获取金币记录
     */
    @GetMapping("/coin-history")
    public ResponseEntity<ApiResponse<List<CoinHistoryResponse>>> getCoinHistory(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        List<CoinHistoryResponse> history = userService.getCoinHistory(user.getId(), page, size);

        return ResponseEntity.ok(ApiResponse.success(history));
    }

    /**
     * 检查用户名是否可用
     */
    @GetMapping("/check-username")
    public ResponseEntity<ApiResponse<Boolean>> checkUsername(@RequestParam String username) {
        boolean available = userService.isUsernameAvailable(username);
        return ResponseEntity.ok(ApiResponse.success(available));
    }

    /**
     * 检查邮箱是否可用
     */
    @GetMapping("/check-email")
    public ResponseEntity<ApiResponse<Boolean>> checkEmail(@RequestParam String email) {
        boolean available = userService.isEmailAvailable(email);
        return ResponseEntity.ok(ApiResponse.success(available));
    }
}
