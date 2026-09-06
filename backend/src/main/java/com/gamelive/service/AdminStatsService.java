package com.gamelive.service;

import com.gamelive.dto.response.AdminRoomDetailResponse;
import com.gamelive.dto.response.AdminStatsResponse;
import com.gamelive.dto.response.ChatMessageResponse;
import com.gamelive.entity.*;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 后台管理统计服务
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class AdminStatsService {

    private final RoomRepository roomRepository;
    private final UserRepository userRepository;
    private final GiftRecordRepository giftRecordRepository;
    private final GameSessionRepository gameSessionRepository;
    private final CoinTransactionRepository coinTransactionRepository;
    private final ForumPostRepository forumPostRepository;

    /**
     * 获取概览统计数据
     */
    @Transactional(readOnly = true)
    public AdminStatsResponse.OverviewStats getOverviewStats() {
        LocalDateTime todayStart = LocalDate.now().atStartOfDay();
        LocalDateTime todayEnd = todayStart.plusDays(1);

        // 房间统计
        long totalRooms = roomRepository.count();
        long liveRooms = roomRepository.countLiveRooms();
        long totalViewers = roomRepository.sumLiveViewers();

        // 用户统计
        long totalUsers = userRepository.count();
        long todayNewUsers = userRepository.count(); // TODO: 需要添加创建时间查询

        // 今日礼物统计（GiftRecordRepository 无按时间范围查询方法，按 createTime 倒序全量取后过滤）
        List<GiftRecord> todayGifts = giftRecordRepository.findAll(Sort.by(Sort.Direction.DESC, "createTime"))
                .stream()
                .filter(g -> g.getCreateTime().isAfter(todayStart) && g.getCreateTime().isBefore(todayEnd))
                .collect(Collectors.toList());
        long todayGiftCount = todayGifts.size();
        long todayGiftValue = todayGifts.stream().mapToLong(GiftRecord::getTotalDiamonds).sum();

        return AdminStatsResponse.OverviewStats.builder()
                .totalRooms(totalRooms)
                .liveRooms(liveRooms)
                .totalViewers(totalViewers)
                .totalUsers(totalUsers)
                .todayGifts(todayGiftCount)
                .todayGiftValue(todayGiftValue)
                .todayNewUsers(todayNewUsers)
                .build();
    }

    /**
     * 获取所有直播房间列表
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.RoomStats> getAllRooms() {
        List<Room> rooms = roomRepository.findAll(Sort.by(Sort.Direction.DESC, "currentOnline"));
        return rooms.stream().map(this::convertToRoomStats).collect(Collectors.toList());
    }

    /**
     * 获取热门房间（按在线人数排序）
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.RoomStats> getPopularRooms(int limit) {
        List<Room> rooms = roomRepository.findLiveRooms();
        return rooms.stream()
                .sorted((r1, r2) -> r2.getCurrentOnline().compareTo(r1.getCurrentOnline()))
                .limit(limit)
                .map(this::convertToRoomStats)
                .collect(Collectors.toList());
    }

    /**
     * 获取房间详情
     */
    @Transactional(readOnly = true)
    public AdminRoomDetailResponse getRoomDetail(String roomId) {
        Room room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room == null) {
            return null;
        }

        LocalDateTime todayStart = LocalDate.now().atStartOfDay();
        LocalDateTime todayEnd = todayStart.plusDays(1);

        // 获取礼物统计
        Page<GiftRecord> giftRecords = giftRecordRepository.findByRoomId(roomId, PageRequest.of(0, 1000));
        Long totalGifts = (long) giftRecords.getContent().size();
        Long totalGiftDiamonds = giftRecords.getContent().stream()
                .mapToLong(GiftRecord::getTotalDiamonds)
                .sum();

        // 今日礼物
        Long todayGifts = giftRecords.getContent().stream()
                .filter(g -> g.getCreateTime().isAfter(todayStart))
                .count();
        Long todayGiftDiamonds = giftRecords.getContent().stream()
                .filter(g -> g.getCreateTime().isAfter(todayStart))
                .mapToLong(GiftRecord::getTotalDiamonds)
                .sum();

        return AdminRoomDetailResponse.builder()
                .roomId(room.getRoomId())
                .name(room.getName())
                .description(room.getDescription())
                .coverImage(room.getCoverImage())
                .anchorUsername(room.getAnchor().getUsername())
                .anchorNickname(room.getAnchor().getNickname())
                .anchorAvatar(room.getAnchor().getAvatar())
                .maxSeats(room.getMaxSeats())
                .currentOnline(room.getCurrentOnline())
                .maxOnline(room.getMaxOnline())
                .status(room.getStatus().name())
                .isPrivate(room.getIsPrivate())
                .allowGift(room.getAllowGift())
                .allowJoinMic(room.getAllowJoinMic())
                .createTime(room.getCreateTime())
                .totalGifts(totalGifts)
                .totalGiftDiamonds(totalGiftDiamonds)
                .todayGifts(todayGifts)
                .todayGiftDiamonds(todayGiftDiamonds)
                .build();
    }

    /**
     * 获取礼物记录列表
     */
    @Transactional(readOnly = true)
    public Page<GiftRecord> getGiftRecords(String roomId, int page, int size) {
        if (roomId != null && !roomId.isEmpty()) {
            return giftRecordRepository.findByRoomId(roomId, PageRequest.of(page, size));
        }
        return giftRecordRepository.findAll(PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "createTime")));
    }

    /**
     * 获取热门收礼者
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.GiftStats> getTopReceivers(int limit) {
        LocalDateTime thirtyDaysAgo = LocalDateTime.now().minusDays(30);
        
        // 获取所有收礼用户
        List<User> users = userRepository.findAll();
        return users.stream()
                .filter(u -> u.getEarnedGiftValue() > 0)
                .sorted((u1, u2) -> u2.getEarnedGiftValue().compareTo(u1.getEarnedGiftValue()))
                .limit(limit)
                .map(u -> AdminStatsResponse.GiftStats.builder()
                        .userId(u.getId())
                        .username(u.getUsername())
                        .nickname(u.getNickname())
                        .avatar(u.getAvatar())
                        .totalDiamonds(u.getEarnedGiftValue())
                        .build())
                .collect(Collectors.toList());
    }

    /**
     * 获取热门送礼者
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.GiftStats> getTopSenders(int limit) {
        List<User> users = userRepository.findAll();
        return users.stream()
                .filter(u -> u.getTotalGiftValue() > 0)
                .sorted((u1, u2) -> u2.getTotalGiftValue().compareTo(u1.getTotalGiftValue()))
                .limit(limit)
                .map(u -> AdminStatsResponse.GiftStats.builder()
                        .userId(u.getId())
                        .username(u.getUsername())
                        .nickname(u.getNickname())
                        .avatar(u.getAvatar())
                        .totalDiamonds(u.getTotalGiftValue())
                        .build())
                .collect(Collectors.toList());
    }

    /**
     * 获取用户列表
     */
    @Transactional(readOnly = true)
    public Page<User> getUsers(int page, int size) {
        return userRepository.findAll(PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "createTime")));
    }

    /**
     * 获取用户详情
     */
    @Transactional(readOnly = true)
    public AdminStatsResponse.UserStats getUserDetail(Long userId) {
        User user = userRepository.findById(userId).orElse(null);
        if (user == null) {
            return null;
        }
        return convertToUserStats(user);
    }

    /**
     * 获取观众趋势数据（最近7天）
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.ChartData> getViewerTrend() {
        List<AdminStatsResponse.ChartData> trend = new ArrayList<>();
        DateTimeFormatter formatter = DateTimeFormatter.ofPattern("MM-dd");
        
        for (int i = 6; i >= 0; i--) {
            LocalDate date = LocalDate.now().minusDays(i);
            String dateStr = date.format(formatter);
            
            // 模拟数据 - 实际应该从数据库统计
            long viewers = roomRepository.sumLiveViewers();
            viewers = (long) (viewers * (0.8 + Math.random() * 0.4)); // 添加一些变化
            
            trend.add(AdminStatsResponse.ChartData.builder()
                    .date(dateStr)
                    .label(dateStr)
                    .value((long) viewers)
                    .build());
        }
        return trend;
    }

    /**
     * 获取礼物趋势数据（最近7天）
     */
    @Transactional(readOnly = true)
    public List<AdminStatsResponse.ChartData> getGiftTrend() {
        List<AdminStatsResponse.ChartData> trend = new ArrayList<>();
        DateTimeFormatter formatter = DateTimeFormatter.ofPattern("MM-dd");
        
        for (int i = 6; i >= 0; i--) {
            LocalDate date = LocalDate.now().minusDays(i);
            String dateStr = date.format(formatter);
            
            // 模拟数据 - 实际应该从数据库统计
            long gifts = 100 + (long)(Math.random() * 500);
            
            trend.add(AdminStatsResponse.ChartData.builder()
                    .date(dateStr)
                    .label(dateStr)
                    .value(gifts)
                    .build());
        }
        return trend;
    }

    /**
     * 获取完整统计响应
     */
    @Transactional(readOnly = true)
    public AdminStatsResponse getFullStats() {
        return AdminStatsResponse.builder()
                .overview(getOverviewStats())
                .liveRooms(getAllRooms().stream().filter(r -> "LIVE".equals(r.getStatus())).collect(Collectors.toList()))
                .popularRooms(getPopularRooms(10))
                .topReceivers(getTopReceivers(10))
                .topSenders(getTopSenders(10))
                .viewerTrend(getViewerTrend())
                .giftTrend(getGiftTrend())
                .build();
    }

    // ============ 私有转换方法 ============

    private AdminStatsResponse.RoomStats convertToRoomStats(Room room) {
        // 获取房间礼物总数
        Page<GiftRecord> gifts = giftRecordRepository.findByRoomId(room.getRoomId(), PageRequest.of(0, 1));
        Long totalGifts = gifts.getTotalElements();

        return AdminStatsResponse.RoomStats.builder()
                .roomId(room.getRoomId())
                .roomName(room.getName())
                .anchorName(room.getAnchor().getNickname() != null ? room.getAnchor().getNickname() : room.getAnchor().getUsername())
                .currentOnline(room.getCurrentOnline())
                .maxOnline(room.getMaxOnline())
                .status(room.getStatus().name())
                .createTime(room.getCreateTime())
                .totalGifts(totalGifts)
                .build();
    }

    private AdminStatsResponse.UserStats convertToUserStats(User user) {
        return AdminStatsResponse.UserStats.builder()
                .id(user.getId())
                .username(user.getUsername())
                .nickname(user.getNickname())
                .avatar(user.getAvatar())
                .coins(user.getCoins())
                .diamonds(user.getDiamonds())
                .level(user.getLevel())
                .totalGiftSent(user.getTotalGiftValue())
                .totalGiftReceived(user.getEarnedGiftValue())
                .lastLoginTime(user.getLastLoginTime())
                .build();
    }
}
