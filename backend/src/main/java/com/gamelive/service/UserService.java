package com.gamelive.service;

import com.gamelive.dto.request.ChangePasswordRequest;
import com.gamelive.dto.request.UpdateProfileRequest;
import com.gamelive.dto.response.CoinHistoryResponse;
import com.gamelive.dto.response.UserProfileResponse;
import com.gamelive.entity.User;
import com.gamelive.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * 用户服务 - 处理用户资料相关业务
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class UserService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final FileStorageService fileStorageService;

    @Value("${olive.upload.avatar-dir:uploads/avatars}")
    private String avatarDir;

    @Value("${olive.upload.max-size:5242880}") // 5MB
    private long maxFileSize;

    /**
     * 获取当前用户资料
     */
    public UserProfileResponse getCurrentProfile(Long userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        UserProfileResponse profile = UserProfileResponse.fromEntity(user);

        // 暂时设置默认值，后续可添加关注等功能后完善
        profile.setFollowingCount(0L);
        profile.setFollowerCount(0L);
        profile.setPostCount(0L);
        profile.setIsFollowed(false);

        return profile;
    }

    /**
     * 获取指定用户资料
     */
    public UserProfileResponse getUserProfile(Long userId, Long currentUserId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        UserProfileResponse profile = UserProfileResponse.fromEntity(user);

        // 检查是否关注
        if (currentUserId != null && !currentUserId.equals(userId)) {
            // TODO: 检查关注关系
            profile.setIsFollowed(false);
        } else {
            profile.setIsFollowed(false);
        }

        profile.setFollowingCount(0L);
        profile.setFollowerCount(0L);
        profile.setPostCount(0L);

        return profile;
    }

    /**
     * 更新用户资料
     */
    @Transactional
    public UserProfileResponse updateProfile(Long userId, UpdateProfileRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        if (request.getNickname() != null) {
            user.setNickname(request.getNickname());
        }
        if (request.getBio() != null) {
            // User 实体暂无 bio 列，无法落库（需实体迁移后再持久化）
            log.warn("User entity has no 'bio' column, ignoring bio update for user {}", userId);
        }
        if (request.getGender() != null) {
            User.Gender gender = parseGender(request.getGender());
            if (gender != null) {
                user.setGender(gender);
            }
        }
        if (request.getBirthday() != null) {
            // User 实体暂无 birthday 列，无法落库
            log.warn("User entity has no 'birthday' column, ignoring birthday update for user {}", userId);
        }
        if (request.getLocation() != null) {
            // User 实体使用 regionCountry/regionProvince/regionCity/regionDistrict 四级地区列
            log.warn("User entity has no single 'location' column, ignoring location update for user {}", userId);
        }

        user = userRepository.save(user);
        log.info("User profile updated: {}", userId);

        return getCurrentProfile(userId);
    }

    /**
     * 修改密码
     */
    @Transactional
    public void changePassword(Long userId, ChangePasswordRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        // 验证旧密码
        if (!passwordEncoder.matches(request.getOldPassword(), user.getPassword())) {
            throw new RuntimeException("旧密码错误");
        }

        // 更新新密码
        user.setPassword(passwordEncoder.encode(request.getNewPassword()));
        userRepository.save(user);

        log.info("User password changed: {}", userId);
    }

    /**
     * 上传头像
     */
    @Transactional
    public String uploadAvatar(Long userId, MultipartFile file) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        // 验证文件
        if (file.isEmpty()) {
            throw new RuntimeException("文件不能为空");
        }
        if (file.getSize() > maxFileSize) {
            throw new RuntimeException("文件大小不能超过5MB");
        }

        // 验证文件类型
        String contentType = file.getContentType();
        if (contentType == null || !contentType.startsWith("image/")) {
            throw new RuntimeException("只能上传图片文件");
        }

        // 保存文件
        String fileName = userId + "_" + UUID.randomUUID().toString().substring(0, 8);
        String originalExt = "";
        String originalFilename = file.getOriginalFilename();
        if (originalFilename != null && originalFilename.contains(".")) {
            originalExt = originalFilename.substring(originalFilename.lastIndexOf("."));
        }
        fileName += originalExt;

        try {
            Path uploadPath = Paths.get(avatarDir);
            if (!Files.exists(uploadPath)) {
                Files.createDirectories(uploadPath);
            }

            Path filePath = uploadPath.resolve(fileName);
            file.transferTo(filePath.toFile());

            // 更新用户头像URL
            String avatarUrl = "/uploads/avatars/" + fileName;
            user.setAvatar(avatarUrl);
            userRepository.save(user);

            log.info("Avatar uploaded for user {}: {}", userId, avatarUrl);
            return avatarUrl;

        } catch (IOException e) {
            log.error("Failed to upload avatar for user {}", userId, e);
            throw new RuntimeException("头像上传失败: " + e.getMessage());
        }
    }

    /**
     * 获取金币记录
     */
    public List<CoinHistoryResponse> getCoinHistory(Long userId, int page, int size) {
        // TODO: 创建CoinHistory表并查询
        // 目前返回空列表，后续完善
        return List.of();
    }

    /**
     * 检查用户名是否可用
     */
    public boolean isUsernameAvailable(String username) {
        return !userRepository.existsByUsername(username);
    }

    /**
     * 检查邮箱是否可用
     */
    public boolean isEmailAvailable(String email) {
        return !userRepository.existsByEmail(email);
    }

    /**
     * 更新最后登录时间
     */
    @Transactional
    public void updateLastLogin(Long userId) {
        userRepository.findById(userId).ifPresent(user -> {
            user.setLastLoginTime(LocalDateTime.now());
            userRepository.save(user);
        });
    }

    /**
     * 把前端传入的性别字符串解析为 {@link User.Gender}。
     * 大小写不敏感；无法识别时返回 null（调用方不覆盖原有值，保证未知值兼容）。
     */
    private User.Gender parseGender(String value) {
        if (value == null || value.trim().isEmpty()) {
            return null;
        }
        try {
            return User.Gender.valueOf(value.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            log.warn("Unknown gender value ignored: {}", value);
            return null;
        }
    }
}
