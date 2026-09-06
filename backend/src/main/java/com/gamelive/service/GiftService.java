package com.gamelive.service;

import com.gamelive.dto.request.SendGiftRequest;
import com.gamelive.entity.*;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

/**
 * 礼物服务
 * "收银员"功能：处理礼物赠送、金币扣除、主播分成
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class GiftService {

    private final GiftRepository giftRepository;
    private final GiftRecordRepository giftRecordRepository;
    private final CoinTransactionRepository coinTransactionRepository;
    private final UserRepository userRepository;
    private final RoomRepository roomRepository;
    private final WebSocketService webSocketService;
    private final RedisTemplate<String, Object> redisTemplate;

    private static final double ANCHOR_RATIO = 0.6;  // 主播分成比例 60%
    private static final double PLATFORM_RATIO = 0.4;  // 平台分成 40%

    /**
     * 发送礼物
     */
    @Transactional
    public GiftRecord sendGift(User sender, SendGiftRequest request) {
        // 验证礼物存在
        Gift gift = giftRepository.findByGiftId(request.getGiftId())
                .orElseThrow(() -> new RuntimeException("Gift not found"));

        if (!gift.getIsActive()) {
            throw new RuntimeException("Gift is not available");
        }

        // 验证房间存在
        Room room = roomRepository.findByRoomId(request.getRoomId())
                .orElseThrow(() -> new RuntimeException("Room not found"));

        if (!room.getAllowGift()) {
            throw new RuntimeException("Gifting is not allowed in this room");
        }

        // 验证余额
        int quantity = request.getQuantity();
        long totalCost = (long) gift.getPrice() * quantity;

        // 使用分布式锁防止并发问题
        String lockKey = "gift:lock:" + sender.getId();
        Boolean locked = redisTemplate.opsForValue().setIfAbsent(lockKey, "1", 5, TimeUnit.SECONDS);
        
        if (!Boolean.TRUE.equals(locked)) {
            throw new RuntimeException("Please wait, processing another transaction");
        }

        try {
            // 再次检查余额
            User senderEntity = userRepository.findById(sender.getId())
                    .orElseThrow(() -> new RuntimeException("User not found"));

            if (senderEntity.getCoins() < totalCost) {
                throw new RuntimeException("Insufficient balance. Need: " + totalCost + ", Have: " + senderEntity.getCoins());
            }

            // 获取主播
            User anchor = room.getAnchor();

            // 创建礼物记录
            GiftRecord record = GiftRecord.builder()
                    .sender(senderEntity)
                    .receiver(anchor)
                    .room(room)
                    .gift(gift)
                    .quantity(quantity)
                    .totalCoins(totalCost)
                    .totalDiamonds((long) gift.getDiamonds() * quantity)
                    .anchorRevenue((long) (totalCost * ANCHOR_RATIO))
                    .message(request.getMessage())
                    .build();

            // 扣除发送者金币
            int updated = userRepository.updateCoins(senderEntity.getId(), -totalCost);
            if (updated == 0) {
                throw new RuntimeException("Failed to deduct coins");
            }

            // 增加主播金币
            userRepository.updateCoins(anchor.getId(), record.getAnchorRevenue());

            // 更新用户累计送礼/收礼价值
            userRepository.updateTotalGiftValue(senderEntity.getId(), totalCost);
            userRepository.updateEarnedGiftValue(anchor.getId(), record.getAnchorRevenue());

            // 创建交易记录
            createCoinTransaction(senderEntity, CoinTransaction.TransactionType.GIFT_SENT, 
                    -totalCost, "Send gift: " + gift.getName() + " x" + quantity, record.getId());
            
            createCoinTransaction(anchor, CoinTransaction.TransactionType.GIFT_RECEIVED, 
                    record.getAnchorRevenue(), "Receive gift: " + gift.getName() + " from " + senderEntity.getUsername(), record.getId());

            // 保存礼物记录
            record = giftRecordRepository.save(record);

            // 发送礼物特效通知
            Map<String, Object> giftData = Map.of(
                    "giftId", gift.getGiftId(),
                    "giftName", gift.getName(),
                    "quantity", quantity,
                    "sender", senderEntity.getNickname() != null ? senderEntity.getNickname() : senderEntity.getUsername(),
                    "senderId", senderEntity.getId(),
                    "message", request.getMessage() != null ? request.getMessage() : ""
            );
            webSocketService.notifyGift(room.getRoomId(), giftData);

            log.info("Gift sent: {} x{} from {} to {} in room {}", 
                    gift.getName(), quantity, senderEntity.getUsername(), anchor.getUsername(), room.getRoomId());

            return record;

        } finally {
            // 释放锁
            redisTemplate.delete(lockKey);
        }
    }

    /**
     * 获取可用礼物列表
     */
    public java.util.List<Gift> getAvailableGifts() {
        return giftRepository.findByIsActiveTrueOrderBySortOrder();
    }

    /**
     * 获取房间礼物记录
     */
    public java.util.List<GiftRecord> getRoomGiftHistory(String roomId, int page, int size) {
        return giftRecordRepository.findByRoomId(roomId, 
                org.springframework.data.domain.PageRequest.of(page, size)).getContent();
    }

    /**
     * 获取用户送出礼物记录
     */
    public java.util.List<GiftRecord> getUserSentGifts(Long userId, int page, int size) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));
        return giftRecordRepository.findBySenderOrderByCreateTimeDesc(user,
                org.springframework.data.domain.PageRequest.of(page, size)).getContent();
    }

    /**
     * 获取用户收到礼物记录
     */
    public java.util.List<GiftRecord> getUserReceivedGifts(Long userId, int page, int size) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));
        return giftRecordRepository.findByReceiverOrderByCreateTimeDesc(user,
                org.springframework.data.domain.PageRequest.of(page, size)).getContent();
    }

    /**
     * 创建交易记录
     */
    private void createCoinTransaction(User user, CoinTransaction.TransactionType type, 
                                        long amount, String description, Long referenceId) {
        CoinTransaction transaction = CoinTransaction.builder()
                .transactionId(UUID.randomUUID().toString())
                .user(user)
                .type(type)
                .amount(amount)
                .balanceBefore(user.getCoins())
                .balanceAfter(user.getCoins() + amount)
                .description(description)
                .referenceId(referenceId != null ? referenceId.toString() : null)
                .build();
        coinTransactionRepository.save(transaction);
    }
}
