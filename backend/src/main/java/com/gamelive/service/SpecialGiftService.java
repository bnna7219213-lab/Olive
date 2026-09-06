package com.gamelive.service;

import com.gamelive.dto.request.SendSpecialGiftRequest;
import com.gamelive.dto.response.AnchorAccountResponse;
import com.gamelive.dto.response.SpecialGiftRecordResponse;
import com.gamelive.entity.*;
import com.gamelive.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * 特殊礼物发放服务
 * 
 * 功能说明：
 * 1. 后台管理员发放特殊礼物给主播/用户
 * 2. 特殊礼物由充值支付产生，资金汇入主播账户
 * 3. 仅后台管理系统可操作
 * 
 * @author GameLive Team
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class SpecialGiftService {

    private final SpecialGiftRecordRepository specialGiftRecordRepository;
    private final AnchorAccountRepository anchorAccountRepository;
    private final UserRepository userRepository;
    private final RoomRepository roomRepository;
    private final CoinTransactionRepository coinTransactionRepository;

    /**
     * 金币兑换人民币比例 (100金币 = 1元)
     */
    private static final long COINS_TO_CNY_RATIO = 100;

    /**
     * 发放特殊礼物
     */
    @Transactional
    public SpecialGiftRecordResponse sendSpecialGift(SendSpecialGiftRequest request, Long operatorId) {
        log.info("发放特殊礼物 - 操作员: {}, 接收者: {}, 礼物: {}x{}", 
                operatorId, request.getReceiverId(), request.getGiftName(), request.getQuantity());

        // 1. 获取接收者
        User receiver = userRepository.findById(request.getReceiverId())
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        // 2. 获取操作员
        User operator = userRepository.findById(operatorId)
                .orElseThrow(() -> new RuntimeException("操作员不存在"));

        // 3. 获取房间（可选）
        Room room = null;
        if (request.getRoomId() != null) {
            room = roomRepository.findById(request.getRoomId()).orElse(null);
        }

        // 4. 计算总价值
        long totalCoins = request.getCoinValue() * request.getQuantity();
        long cnyValue = totalCoins / COINS_TO_CNY_RATIO;

        // 5. 创建发放记录
        SpecialGiftRecord record = SpecialGiftRecord.builder()
                .recordId(generateRecordId())
                .giftType(request.getGiftType())
                .giftName(request.getGiftName())
                .receiver(receiver)
                .room(room)
                .quantity(request.getQuantity())
                .coinValue(request.getCoinValue())
                .totalCoins(totalCoins)
                .cnyValue(cnyValue)
                .reason(request.getReason())
                .activityId(request.getActivityId())
                .activityName(request.getActivityName())
                .status(SpecialGiftRecord.GiftStatus.PENDING)
                .operator(operator)
                .effectiveTime(request.getScheduledTime() != null ? request.getScheduledTime() : LocalDateTime.now())
                .build();

        // 6. 如果是立即发放（非定时）
        if (request.getScheduledTime() == null || request.getScheduledTime().isBefore(LocalDateTime.now())) {
            // 立即发放
            record.setStatus(SpecialGiftRecord.GiftStatus.DELIVERED);
            record.setDeliverTime(LocalDateTime.now());

            // 7. 将金币汇入主播账户
            deliverToAnchorAccount(receiver, totalCoins, record.getRecordId(), request.getGiftName());
        }

        // 8. 保存记录
        record = specialGiftRecordRepository.save(record);

        log.info("特殊礼物发放成功 - 记录ID: {}", record.getRecordId());
        return SpecialGiftRecordResponse.fromEntity(record);
    }

    /**
     * 将金币汇入主播账户
     */
    @Transactional
    public void deliverToAnchorAccount(User receiver, Long coins, String referenceId, String giftName) {
        // 1. 获取或创建主播账户
        AnchorAccount account = anchorAccountRepository.findByUser(receiver)
                .orElseGet(() -> createAnchorAccount(receiver));

        // 2. 检查账户状态
        if (account.getStatus() != AnchorAccount.AccountStatus.ACTIVE) {
            throw new RuntimeException("主播账户状态异常，无法接收礼物");
        }

        // 3. 更新账户余额
        account.addPlatformBonus(coins);
        anchorAccountRepository.save(account);

        // 4. 创建资金流水记录
        CoinTransaction transaction = CoinTransaction.builder()
                .transactionId(generateTransactionId())
                .user(receiver)
                .type(CoinTransaction.TransactionType.GIFT_RECEIVED)
                .amount(coins)
                .balanceBefore(account.getBalance() - coins)
                .balanceAfter(account.getBalance())
                .description("收到特殊礼物: " + giftName)
                .referenceId(referenceId)
                .status(CoinTransaction.TransactionStatus.COMPLETED)
                .build();
        coinTransactionRepository.save(transaction);

        // 5. 更新用户累计收礼价值
        receiver.setEarnedGiftValue(receiver.getEarnedGiftValue() + coins);
        userRepository.save(receiver);

        log.info("金币已汇入主播账户 - 用户: {}, 金额: {}", receiver.getUsername(), coins);
    }

    /**
     * 创建主播账户
     */
    @Transactional
    public AnchorAccount createAnchorAccount(User user) {
        if (anchorAccountRepository.existsByUserId(user.getId())) {
            return anchorAccountRepository.findByUserId(user.getId()).orElse(null);
        }

        AnchorAccount account = AnchorAccount.builder()
                .user(user)
                .balance(0L)
                .totalRevenue(0L)
                .withdrawnAmount(0L)
                .pendingWithdrawAmount(0L)
                .platformBonus(0L)
                .status(AnchorAccount.AccountStatus.ACTIVE)
                .build();

        return anchorAccountRepository.save(account);
    }

    /**
     * 获取发放记录列表
     */
    public Page<SpecialGiftRecordResponse> getGiftRecords(
            Long receiverId, 
            SpecialGiftRecord.GiftType giftType,
            SpecialGiftRecord.GiftStatus status,
            Pageable pageable) {

        Page<SpecialGiftRecord> records;

        if (receiverId != null) {
            records = specialGiftRecordRepository.findByReceiverId(receiverId, pageable);
        } else if (giftType != null) {
            records = specialGiftRecordRepository.findByGiftTypeOrderByCreateTimeDesc(giftType, pageable);
        } else if (status != null) {
            records = specialGiftRecordRepository.findByStatusOrderByCreateTimeDesc(status, pageable);
        } else {
            records = specialGiftRecordRepository.findAll(pageable);
        }

        return records.map(SpecialGiftRecordResponse::fromEntity);
    }

    /**
     * 根据记录ID获取详情
     */
    public SpecialGiftRecordResponse getRecordById(String recordId) {
        SpecialGiftRecord record = specialGiftRecordRepository.findByRecordId(recordId)
                .orElseThrow(() -> new RuntimeException("记录不存在"));
        return SpecialGiftRecordResponse.fromEntity(record);
    }

    /**
     * 撤销发放记录
     */
    @Transactional
    public void cancelRecord(String recordId, Long operatorId, String reason) {
        SpecialGiftRecord record = specialGiftRecordRepository.findByRecordId(recordId)
                .orElseThrow(() -> new RuntimeException("记录不存在"));

        if (record.getStatus() == SpecialGiftRecord.GiftStatus.CANCELLED) {
            throw new RuntimeException("该记录已被撤销");
        }

        if (record.getStatus() == SpecialGiftRecord.GiftStatus.DELIVERED) {
            // 如果已发放，需要从账户扣除（这里简化处理，实际可能需要更复杂的逻辑）
            log.warn("尝试撤销已发放的特殊礼物: {}", recordId);
            // throw new RuntimeException("已发放的礼物无法撤销");
        }

        User operator = userRepository.findById(operatorId)
                .orElseThrow(() -> new RuntimeException("操作员不存在"));

        record.setStatus(SpecialGiftRecord.GiftStatus.CANCELLED);
        record.setCancelReason(reason);
        record.setCancelledBy(operator);
        record.setCancelledTime(LocalDateTime.now());

        specialGiftRecordRepository.save(record);

        log.info("特殊礼物记录已撤销 - 记录ID: {}, 原因: {}", recordId, reason);
    }

    /**
     * 获取主播账户统计
     */
    public AnchorStatsResponse getAnchorStats() {
        Long totalRevenue = anchorAccountRepository.sumTotalRevenue();
        Long totalBalance = anchorAccountRepository.sumTotalBalance();
        Long totalWithdrawn = anchorAccountRepository.sumWithdrawnAmount();

        return AnchorStatsResponse.builder()
                .totalRevenue(totalRevenue != null ? totalRevenue : 0L)
                .totalBalance(totalBalance != null ? totalBalance : 0L)
                .totalWithdrawn(totalWithdrawn != null ? totalWithdrawn : 0L)
                .totalAccounts(anchorAccountRepository.count())
                .build();
    }

    /**
     * 获取TOP收礼主播
     */
    public List<AnchorAccountResponse> getTopReceivers(int limit) {
        List<AnchorAccount> accounts = anchorAccountRepository
                .findTop10ByStatusOrderByTotalRevenueDesc(AnchorAccount.AccountStatus.ACTIVE);

        return accounts.stream()
                .map(AnchorAccountResponse::fromEntity)
                .collect(Collectors.toList());
    }

    /**
     * 生成记录ID
     */
    private String generateRecordId() {
        return "SG" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();
    }

    /**
     * 生成交易ID
     */
    private String generateTransactionId() {
        return "TX" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();
    }

    /**
     * 主播账户统计响应
     */
    @lombok.Data
    @lombok.Builder
    @lombok.NoArgsConstructor
    @lombok.AllArgsConstructor
    public static class AnchorStatsResponse {
        private Long totalRevenue;
        private Long totalBalance;
        private Long totalWithdrawn;
        private Long totalAccounts;
    }
}
