package com.gamelive.controller;

import com.gamelive.dto.request.SendGiftRequest;
import com.gamelive.dto.response.ApiResponse;
import com.gamelive.entity.Gift;
import com.gamelive.entity.GiftRecord;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.GiftService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 礼物控制器
 */
@RestController
@RequestMapping("/api/gifts")
@RequiredArgsConstructor
@Slf4j
public class GiftController {

    private final GiftService giftService;
    private final CustomUserDetailsService userDetailsService;

    /**
     * 获取可用礼物列表
     */
    @GetMapping
    public ResponseEntity<ApiResponse<List<Gift>>> getGifts() {
        List<Gift> gifts = giftService.getAvailableGifts();
        return ResponseEntity.ok(ApiResponse.success(gifts));
    }

    /**
     * 发送礼物
     */
    @PostMapping("/send")
    public ResponseEntity<ApiResponse<GiftRecord>> sendGift(
            Authentication authentication,
            @Valid @RequestBody SendGiftRequest request) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        GiftRecord record = giftService.sendGift(user, request);
        return ResponseEntity.ok(ApiResponse.success(record));
    }

    /**
     * 获取房间礼物记录
     */
    @GetMapping("/room/{roomId}")
    public ResponseEntity<ApiResponse<List<GiftRecord>>> getRoomGifts(
            @PathVariable String roomId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        
        List<GiftRecord> records = giftService.getRoomGiftHistory(roomId, page, size);
        return ResponseEntity.ok(ApiResponse.success(records));
    }

    /**
     * 获取我送出的礼物
     */
    @GetMapping("/sent")
    public ResponseEntity<ApiResponse<List<GiftRecord>>> getSentGifts(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        List<GiftRecord> records = giftService.getUserSentGifts(user.getId(), page, size);
        return ResponseEntity.ok(ApiResponse.success(records));
    }

    /**
     * 获取我收到的礼物
     */
    @GetMapping("/received")
    public ResponseEntity<ApiResponse<List<GiftRecord>>> getReceivedGifts(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        List<GiftRecord> records = giftService.getUserReceivedGifts(user.getId(), page, size);
        return ResponseEntity.ok(ApiResponse.success(records));
    }
}
