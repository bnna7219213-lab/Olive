package com.gamelive.controller;

import com.gamelive.dto.request.SendSpecialGiftRequest;
import com.gamelive.dto.response.AdminRoomDetailResponse;
import com.gamelive.dto.response.AdminStatsResponse;
import com.gamelive.dto.response.AnchorAccountResponse;
import com.gamelive.dto.response.SpecialGiftRecordResponse;
import com.gamelive.entity.AnchorAccount;
import com.gamelive.entity.GiftRecord;
import com.gamelive.entity.SpecialGiftRecord;
import com.gamelive.entity.User;
import com.gamelive.entity.WithdrawRequest;
import com.gamelive.service.AdminStatsService;
import com.gamelive.service.AnchorAccountService;
import com.gamelive.service.SpecialGiftService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 后台管理系统控制器
 * 提供 Thymeleaf 模板页面
 */
@Controller
@RequestMapping("/admin")
@RequiredArgsConstructor
@Slf4j
public class AdminController {

    private final AdminStatsService adminStatsService;
    private final AnchorAccountService anchorAccountService;
    private final SpecialGiftService specialGiftService;

    /**
     * 后台管理首页/仪表盘
     */
    @GetMapping("/")
    public String dashboard(Model model) {
        AdminStatsResponse stats = adminStatsService.getFullStats();
        model.addAttribute("stats", stats);
        return "admin/dashboard";
    }

    /**
     * 仪表盘页面（别名）
     */
    @GetMapping("/dashboard")
    public String dashboardPage(Model model) {
        return dashboard(model);
    }

    // ============ 房间管理 ============

    /**
     * 房间列表页面
     */
    @GetMapping("/rooms")
    public String roomsPage(Model model) {
        List<AdminStatsResponse.RoomStats> rooms = adminStatsService.getAllRooms();
        model.addAttribute("rooms", rooms);
        model.addAttribute("totalRooms", rooms.size());
        model.addAttribute("liveRooms", rooms.stream().filter(r -> "LIVE".equals(r.getStatus())).count());
        return "admin/rooms";
    }

    /**
     * 房间详情页面
     */
    @GetMapping("/rooms/{roomId}")
    public String roomDetailPage(@PathVariable String roomId, Model model) {
        AdminRoomDetailResponse detail = adminStatsService.getRoomDetail(roomId);
        if (detail == null) {
            return "redirect:/admin/rooms";
        }
        model.addAttribute("room", detail);
        return "admin/room-detail";
    }

    /**
     * 获取房间详情数据 (API)
     */
    @GetMapping("/api/rooms/{roomId}")
    @ResponseBody
    public AdminRoomDetailResponse getRoomDetail(@PathVariable String roomId) {
        return adminStatsService.getRoomDetail(roomId);
    }

    // ============ 礼物统计 ============

    /**
     * 礼物统计页面
     */
    @GetMapping("/gifts")
    public String giftsPage(
            @RequestParam(required = false) String roomId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            Model model) {
        
        Page<GiftRecord> giftPage = adminStatsService.getGiftRecords(roomId, page, size);
        List<AdminStatsResponse.GiftStats> topReceivers = adminStatsService.getTopReceivers(10);
        List<AdminStatsResponse.GiftStats> topSenders = adminStatsService.getTopSenders(10);
        
        model.addAttribute("gifts", giftPage.getContent());
        model.addAttribute("giftPage", giftPage);
        model.addAttribute("topReceivers", topReceivers);
        model.addAttribute("topSenders", topSenders);
        model.addAttribute("selectedRoomId", roomId);
        
        return "admin/gifts";
    }

    /**
     * 获取礼物记录列表 (API)
     */
    @GetMapping("/api/gifts")
    @ResponseBody
    public Page<GiftRecord> getGiftRecords(
            @RequestParam(required = false) String roomId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminStatsService.getGiftRecords(roomId, page, size);
    }

    // ============ 用户管理 ============

    /**
     * 用户列表页面
     */
    @GetMapping("/users")
    public String usersPage(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            Model model) {
        
        Page<User> userPage = adminStatsService.getUsers(page, size);
        model.addAttribute("users", userPage.getContent());
        model.addAttribute("userPage", userPage);
        
        return "admin/users";
    }

    /**
     * 用户详情页面
     */
    @GetMapping("/users/{userId}")
    public String userDetailPage(@PathVariable Long userId, Model model) {
        AdminStatsResponse.UserStats user = adminStatsService.getUserDetail(userId);
        if (user == null) {
            return "redirect:/admin/users";
        }
        model.addAttribute("user", user);
        return "admin/user-detail";
    }

    /**
     * 获取用户详情 (API)
     */
    @GetMapping("/api/users/{userId}")
    @ResponseBody
    public AdminStatsResponse.UserStats getUserDetail(@PathVariable Long userId) {
        return adminStatsService.getUserDetail(userId);
    }

    // ============ 统计图表 ============

    /**
     * 获取观众趋势数据 (API)
     */
    @GetMapping("/api/stats/viewer-trend")
    @ResponseBody
    public List<AdminStatsResponse.ChartData> getViewerTrend() {
        return adminStatsService.getViewerTrend();
    }

    /**
     * 获取礼物趋势数据 (API)
     */
    @GetMapping("/api/stats/gift-trend")
    @ResponseBody
    public List<AdminStatsResponse.ChartData> getGiftTrend() {
        return adminStatsService.getGiftTrend();
    }

    /**
     * 获取概览统计 (API)
     */
    @GetMapping("/api/stats/overview")
    @ResponseBody
    public AdminStatsResponse.OverviewStats getOverviewStats() {
        return adminStatsService.getOverviewStats();
    }

    /**
     * 热门房间 (API)
     */
    @GetMapping("/api/stats/popular-rooms")
    @ResponseBody
    public List<AdminStatsResponse.RoomStats> getPopularRooms(@RequestParam(defaultValue = "10") int limit) {
        return adminStatsService.getPopularRooms(limit);
    }

    /**
     * 热门收礼者 (API)
     */
    @GetMapping("/api/stats/top-receivers")
    @ResponseBody
    public List<AdminStatsResponse.GiftStats> getTopReceivers(@RequestParam(defaultValue = "10") int limit) {
        return adminStatsService.getTopReceivers(limit);
    }

    /**
     * 热门送礼者 (API)
     */
    @GetMapping("/api/stats/top-senders")
    @ResponseBody
    public List<AdminStatsResponse.GiftStats> getTopSenders(@RequestParam(defaultValue = "10") int limit) {
        return adminStatsService.getTopSenders(limit);
    }

    // ============ 主播账户管理 ============

    /**
     * 主播账户列表页面
     */
    @GetMapping("/anchors")
    public String anchorsPage(
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            Model model) {

        AnchorAccount.AccountStatus accountStatus = null;
        if (status != null && !status.isEmpty()) {
            accountStatus = AnchorAccount.AccountStatus.valueOf(status.toUpperCase());
        }

        Pageable pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "totalRevenue"));
        Page<AnchorAccountResponse> accounts = anchorAccountService.getAccounts(accountStatus, pageable);

        // 获取统计数据
        SpecialGiftService.AnchorStatsResponse stats = specialGiftService.getAnchorStats();

        model.addAttribute("accounts", accounts.getContent());
        model.addAttribute("accountPage", accounts);
        model.addAttribute("stats", stats);
        model.addAttribute("selectedStatus", status);

        return "admin/anchors";
    }

    /**
     * 主播账户详情页面
     */
    @GetMapping("/anchors/{userId}")
    public String anchorDetailPage(@PathVariable Long userId, Model model) {
        AnchorAccountResponse account = anchorAccountService.getAccountByUserId(userId);
        if (account == null) {
            return "redirect:/admin/anchors";
        }

        // 获取资金流水
        var transactions = anchorAccountService.getAccountTransactions(userId);

        // 获取提现记录
        Pageable pageable = PageRequest.of(0, 20, Sort.by(Sort.Direction.DESC, "createTime"));
        Page<WithdrawRequest> withdraws = anchorAccountService.getUserWithdraws(userId, pageable);

        model.addAttribute("account", account);
        model.addAttribute("transactions", transactions);
        model.addAttribute("withdraws", withdraws.getContent());

        return "admin/anchor-detail";
    }

    /**
     * 获取主播账户列表 (API)
     */
    @GetMapping("/api/anchors")
    @ResponseBody
    public Page<AnchorAccountResponse> getAnchors(
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        AnchorAccount.AccountStatus accountStatus = null;
        if (status != null && !status.isEmpty()) {
            accountStatus = AnchorAccount.AccountStatus.valueOf(status.toUpperCase());
        }

        Pageable pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "totalRevenue"));
        return anchorAccountService.getAccounts(accountStatus, pageable);
    }

    /**
     * 获取主播账户详情 (API)
     */
    @GetMapping("/api/anchors/{userId}")
    @ResponseBody
    public AnchorAccountResponse getAnchorAccount(@PathVariable Long userId) {
        return anchorAccountService.getAccountByUserId(userId);
    }

    /**
     * 获取主播账户统计 (API)
     */
    @GetMapping("/api/anchors/stats")
    @ResponseBody
    public SpecialGiftService.AnchorStatsResponse getAnchorStats() {
        return specialGiftService.getAnchorStats();
    }

    /**
     * 审核提现申请 - 通过 (API)
     */
    @PostMapping("/api/anchors/withdraw/{requestId}/approve")
    @ResponseBody
    public Map<String, Object> approveWithdraw(
            @PathVariable String requestId,
            @RequestParam(required = false) String remark) {

        // TODO: 从 Security Context 获取当前管理员ID
        Long adminId = 1L;

        anchorAccountService.approveWithdraw(requestId, adminId, remark);
        return Map.of("success", true, "message", "提现申请已通过");
    }

    /**
     * 审核提现申请 - 拒绝 (API)
     */
    @PostMapping("/api/anchors/withdraw/{requestId}/reject")
    @ResponseBody
    public Map<String, Object> rejectWithdraw(
            @PathVariable String requestId,
            @RequestParam String reason) {

        // TODO: 从 Security Context 获取当前管理员ID
        Long adminId = 1L;

        anchorAccountService.rejectWithdraw(requestId, adminId, reason);
        return Map.of("success", true, "message", "提现申请已拒绝");
    }

    /**
     * 确认提现打款完成 (API)
     */
    @PostMapping("/api/anchors/withdraw/{requestId}/complete")
    @ResponseBody
    public Map<String, Object> completeWithdraw(@PathVariable String requestId) {
        anchorAccountService.completeWithdraw(requestId);
        return Map.of("success", true, "message", "提现已确认完成");
    }

    // ============ 特殊礼物发放 ============

    /**
     * 特殊礼物发放页面
     */
    @GetMapping("/special-gifts")
    public String specialGiftsPage(
            @RequestParam(required = false) Long receiverId,
            @RequestParam(required = false) String giftType,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            Model model) {

        SpecialGiftRecord.GiftType type = null;
        if (giftType != null && !giftType.isEmpty()) {
            type = SpecialGiftRecord.GiftType.valueOf(giftType.toUpperCase());
        }

        SpecialGiftRecord.GiftStatus giftStatus = null;
        if (status != null && !status.isEmpty()) {
            giftStatus = SpecialGiftRecord.GiftStatus.valueOf(status.toUpperCase());
        }

        Pageable pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "createTime"));
        Page<SpecialGiftRecordResponse> records = specialGiftService.getGiftRecords(receiverId, type, giftStatus, pageable);

        // 获取统计数据
        SpecialGiftService.AnchorStatsResponse stats = specialGiftService.getAnchorStats();

        model.addAttribute("records", records.getContent());
        model.addAttribute("recordPage", records);
        model.addAttribute("stats", stats);
        model.addAttribute("selectedReceiverId", receiverId);
        model.addAttribute("selectedGiftType", giftType);
        model.addAttribute("selectedStatus", status);

        return "admin/special-gifts";
    }

    /**
     * 发放特殊礼物页面
     */
    @GetMapping("/special-gifts/send")
    public String sendGiftPage(Model model) {
        // 获取TOP主播列表用于选择
        List<AnchorAccountResponse> topAnchors = specialGiftService.getTopReceivers(50);
        model.addAttribute("topAnchors", topAnchors);
        return "admin/send-special-gift";
    }

    /**
     * 获取特殊礼物发放记录列表 (API)
     */
    @GetMapping("/api/special-gifts")
    @ResponseBody
    public Page<SpecialGiftRecordResponse> getSpecialGiftRecords(
            @RequestParam(required = false) Long receiverId,
            @RequestParam(required = false) String giftType,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {

        SpecialGiftRecord.GiftType type = null;
        if (giftType != null && !giftType.isEmpty()) {
            type = SpecialGiftRecord.GiftType.valueOf(giftType.toUpperCase());
        }

        SpecialGiftRecord.GiftStatus giftStatus = null;
        if (status != null && !status.isEmpty()) {
            giftStatus = SpecialGiftRecord.GiftStatus.valueOf(status.toUpperCase());
        }

        Pageable pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "createTime"));
        return specialGiftService.getGiftRecords(receiverId, type, giftStatus, pageable);
    }

    /**
     * 发放特殊礼物 (API)
     */
    @PostMapping("/api/special-gifts")
    @ResponseBody
    public Map<String, Object> sendSpecialGift(@Valid @RequestBody SendSpecialGiftRequest request) {
        // TODO: 从 Security Context 获取当前管理员ID
        Long adminId = 1L;

        SpecialGiftRecordResponse result = specialGiftService.sendSpecialGift(request, adminId);
        return Map.of("success", true, "message", "特殊礼物发放成功", "record", result);
    }

    /**
     * 撤销特殊礼物发放 (API)
     */
    @PostMapping("/api/special-gifts/{recordId}/cancel")
    @ResponseBody
    public Map<String, Object> cancelSpecialGift(
            @PathVariable String recordId,
            @RequestParam String reason) {

        // TODO: 从 Security Context 获取当前管理员ID
        Long adminId = 1L;

        specialGiftService.cancelRecord(recordId, adminId, reason);
        return Map.of("success", true, "message", "特殊礼物记录已撤销");
    }

    /**
     * 获取特殊礼物记录详情 (API)
     */
    @GetMapping("/api/special-gifts/{recordId}")
    @ResponseBody
    public SpecialGiftRecordResponse getSpecialGiftRecord(@PathVariable String recordId) {
        return specialGiftService.getRecordById(recordId);
    }
}
