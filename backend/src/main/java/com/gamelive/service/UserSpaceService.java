package com.gamelive.service;

import com.gamelive.entity.*;
import com.gamelive.repository.*;
import com.gamelive.dto.response.UserSpaceResponse;
import com.gamelive.dto.response.ForumPostResponse;
import com.gamelive.dto.response.UserProfileResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZoneId;
import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@Slf4j
public class UserSpaceService {
    
    private final UserRepository userRepository;
    private final ForumPostRepository forumPostRepository;
    private final FollowRepository followRepository;
    private final RoomRepository roomRepository;
    private final LiveHistoryRepository liveHistoryRepository;

    /**
     * 获取用户空间信息
     */
    public UserSpaceResponse getUserSpace(String userId, String currentUserId) {
        User user = findUser(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));
        
        UserSpaceResponse response = new UserSpaceResponse();
        response.setUserId(String.valueOf(user.getId()));
        response.setUserName(user.getNickname());
        response.setAvatar(user.getAvatar());
        // User 实体暂无 bio 列
        response.setBio(null);
        response.setCreatedAt(toDate(user.getCreateTime()));
        
        // 统计数据
        response.setFollowerCount((int) followRepository.countByFollowerId(userId));
        response.setFollowingCount((int) followRepository.countByFollowingId(userId));
        response.setPostCount((int) forumPostRepository.countByUserIdAndStatus(
                user.getId(), ForumPost.PostStatus.NORMAL));
        response.setLiveCount((int) liveHistoryRepository.countByUserId(userId));
        
        // 检查是否关注
        if (currentUserId != null) {
            response.setFollowing(followRepository.existsByFollowerIdAndFollowingId(currentUserId, userId));
        }
        
        // 检查是否正在直播
        Optional<Room> liveRoom = roomRepository.findActiveLiveRoomByUserId(userId);
        if (liveRoom.isPresent()) {
            Room room = liveRoom.get();
            UserSpaceResponse.LiveStatusResponse liveStatus = new UserSpaceResponse.LiveStatusResponse();
            liveStatus.setRoomId(room.getRoomId());
            liveStatus.setTitle(room.getName());
            liveStatus.setCoverUrl(room.getCoverImage());
            // Room 实体无 liveType 列（liveType 存于 LiveHistory）
            liveStatus.setLiveType(null);
            liveStatus.setViewerCount(room.getCurrentOnline() != null ? room.getCurrentOnline() : 0);
            // Room 实体无开播时间列，用房间创建时间近似
            liveStatus.setStartedAt(toDate(room.getCreateTime()));
            response.setCurrentLive(liveStatus);
        }
        
        return response;
    }

    /**
     * 获取用户的帖子列表
     */
    public List<ForumPostResponse> getUserPosts(String userId, int page, int pageSize) {
        Long numericUserId = parseUserId(userId);
        if (numericUserId == null) {
            return List.of();
        }
        List<ForumPost> posts = forumPostRepository
                .findByUserIdAndStatusOrderByCreatedAtDesc(numericUserId, ForumPost.PostStatus.NORMAL,
                        PageRequest.of(Math.max(page - 1, 0), pageSize))
                .getContent();
        return posts.stream()
                .map(this::convertToPostResponse)
                .collect(Collectors.toList());
    }

    /**
     * 获取用户的直播历史
     */
    public List<UserSpaceResponse.LiveStatusResponse> getUserLiveHistory(String userId, int page, int pageSize) {
        List<LiveHistory> histories = liveHistoryRepository.findByUserIdOrderByStartedAtDesc(userId, page, pageSize);
        return histories.stream()
                .map(history -> {
                    UserSpaceResponse.LiveStatusResponse liveStatus = new UserSpaceResponse.LiveStatusResponse();
                    liveStatus.setRoomId(history.getRoomId());
                    liveStatus.setTitle(history.getTitle());
                    liveStatus.setCoverUrl(history.getCoverUrl());
                    liveStatus.setLiveType(history.getLiveType());
                    liveStatus.setViewerCount(history.getPeakViewers() != null ? history.getPeakViewers() : 0);
                    liveStatus.setStartedAt(history.getStartedAt());
                    return liveStatus;
                })
                .collect(Collectors.toList());
    }

    /**
     * 关注用户
     */
    @Transactional
    public boolean followUser(String followerId, String followingId) {
        if (followerId.equals(followingId)) {
            throw new RuntimeException("不能关注自己");
        }
        
        if (followRepository.existsByFollowerIdAndFollowingId(followerId, followingId)) {
            throw new RuntimeException("已关注该用户");
        }
        
        Follow follow = new Follow();
        follow.setFollowerId(followerId);
        follow.setFollowingId(followingId);
        follow.setCreatedAt(new Date());
        followRepository.save(follow);
        
        return true;
    }

    /**
     * 取消关注
     */
    @Transactional
    public boolean unfollowUser(String followerId, String followingId) {
        followRepository.deleteByFollowerIdAndFollowingId(followerId, followingId);
        return true;
    }

    private ForumPostResponse convertToPostResponse(ForumPost post) {
        ForumPostResponse response = new ForumPostResponse();
        response.setId(post.getId());
        response.setTitle(post.getTitle());
        response.setContent(post.getContent());
        response.setCategory(post.getCategory());
        response.setUserId(post.getUserId());
        response.setAuthorNickname(post.getAuthor() != null ? post.getAuthor().getNickname() : "");
        response.setAuthorAvatar(post.getAuthor() != null ? post.getAuthor().getAvatar() : "");
        response.setViewCount(post.getViewCount() != null ? post.getViewCount() : 0);
        response.setLikeCount(post.getLikeCount() != null ? post.getLikeCount() : 0);
        response.setCommentCount(post.getCommentCount() != null ? post.getCommentCount() : 0);
        response.setCreatedAt(post.getCreatedAt());
        response.setIsPinned(post.getIsPinned());
        response.setIsEssence(post.getIsEssence());
        return response;
    }

    /**
     * 按数字主键或用户名查找用户。
     * Follow/LiveHistory 存的是字符串形式的用户标识，因此两种口径都兼容。
     */
    private Optional<User> findUser(String userId) {
        Long id = parseUserId(userId);
        if (id != null) {
            Optional<User> byId = userRepository.findById(id);
            if (byId.isPresent()) {
                return byId;
            }
        }
        return userRepository.findByUsername(userId);
    }

    /**
     * 把字符串形式的用户标识解析为数字主键，非数字返回 null。
     */
    private Long parseUserId(String userId) {
        if (userId == null || userId.trim().isEmpty()) {
            return null;
        }
        try {
            return Long.parseLong(userId.trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /**
     * LocalDateTime -> java.util.Date，null 安全。
     */
    private Date toDate(java.time.LocalDateTime time) {
        return time != null ? Date.from(time.atZone(ZoneId.systemDefault()).toInstant()) : null;
    }
}
