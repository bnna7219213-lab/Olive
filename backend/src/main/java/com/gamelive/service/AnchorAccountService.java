package com.gamelive.service;

import com.gamelive.dto.response.AnchorAccountResponse;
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
 * 主播账户服务
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class AnchorAccountService {

    private final AnchorAccountRepository anchorAccountRepository;
    private final UserRepository userRepository;
    private final WithdrawRequestRepository withdrawRequestRepository;
    private final CoinTransactionRepository coinTransactionRepository;

    /**
     * 最低提现金额（金币）
     */
    private static final long MIN_WITHDRAW_AMOUNT = 10000L; // 100元 = 10000金币

    /**
     * 提现手续费率
     */
    private static final double WITHDRAW_FEE_RATE = 0.05; // 5%

    /**
     * 金币兑换人民币比例
     */
    private static final long COINS_TO_CNY_RATIO = 100;

    /**
     * 获取主播账户列表
     */
    public Page<AnchorAccountResponse> getAccounts(AnchorAccount.AccountStatus status, Pageable pageable) {
        Page<AnchorAccount> accounts;
        if (status != null) {
            accounts = anchorAccountRepository.findAllByStatusWithUser(status, pageable);
        } else {
            accounts = anchorAccountRepository.findAll(pageable);
        }
        return accounts.map(AnchorAccountResponse::fromEntity);
    }

    /**
     * 获取主播账户详情
     */
    public AnchorAccountResponse getAccountByUserId(Long userId) {
        AnchorAccount account = anchorAccountRepository.findByUserId(userId)
                .orElseThrow(() -> new RuntimeException("主播账户不存在"));
        return AnchorAccountResponse.fromEntity(account);
    }

    /**
     * 获取或创建主播账户
     */
    @Transactional
    public AnchorAccount getOrCreateAccount(Long userId) {
        return anchorAccountRepository.findByUserId(userId)
                .orElseGet(() -> {
                    User user = userRepository.findById(userId)
                            .orElseThrow(() -> new RuntimeException("用户不存在"));
                    return createAccount(user);
                });
    }

    /**
     * 创建主播账户
     */
    @Transactional
    public AnchorAccount createAccount(User user) {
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
     * 申请提现
     */
    @Transactional
    public WithdrawRequest applyWithdraw(Long userId, Long amount, WithdrawRequest.WithdrawMethod method,
                                          String accountInfo, String accountName) {
        // 1. 验证金额
        if (amount < MIN_WITHDRAW_AMOUNT) {
            throw new RuntimeException("最低提现金额为 " + (MIN_WITHDRAW_AMOUNT / COINS_TO_CNY_RATIO) + " 元");
        }

        // 2. 获取账户（加锁）
        AnchorAccount account = anchorAccountRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new RuntimeException("主播账户不存在"));

        // 3. 检查账户状态
        if (account.getStatus() != AnchorAccount.AccountStatus.ACTIVE) {
            throw new RuntimeException("账户状态异常，无法提现");
        }

        // 4. 检查是否有待处理提现
        if (account.getPendingWithdrawAmount() > 0) {
            throw new RuntimeException("存在待处理的提现申请，请等待处理完成");
        }

        // 5. 检查余额
        if (account.getBalance() < amount) {
            throw new RuntimeException("余额不足");
        }

        // 6. 计算手续费和实际到账
        long fee = (long) (amount * WITHDRAW_FEE_RATE);
        long actualAmount = amount - fee;
        long cnyValue = amount / COINS_TO_CNY_RATIO;

        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("用户不存在"));

        // 7. 创建提现申请
        WithdrawRequest request = WithdrawRequest.builder()
                .requestId(generateRequestId())
                .user(user)
                .account(account)
                .amount(amount)
                .amountCny(cnyValue)
                .fee(fee)
                .actualAmount(actualAmount)
                .method(method)
                .accountInfo(accountInfo)
                .accountName(accountName)
                .status(WithdrawRequest.WithdrawStatus.PENDING)
                .build();

        // 8. 冻结余额
        account.subtractBalance(amount);
        anchorAccountRepository.save(account);

        // 9. 保存申请
        request = withdrawRequestRepository.save(request);

        log.info("提现申请已提交 - 用户: {}, 金额: {}, 手续费: {}", user.getUsername(), amount, fee);
        return request;
    }

    /**
     * 审核提现申请 - 通过
     */
    @Transactional
    public void approveWithdraw(String requestId, Long reviewerId, String remark) {
        WithdrawRequest request = withdrawRequestRepository.findByRequestIdAndStatusForUpdate(
                requestId, WithdrawRequest.WithdrawStatus.PENDING)
                .orElseThrow(() -> new RuntimeException("提现申请不存在或状态异常"));

        User reviewer = userRepository.findById(reviewerId)
                .orElseThrow(() -> new RuntimeException("审核员不存在"));

        // 更新申请状态
        request.setStatus(WithdrawRequest.WithdrawStatus.APPROVED);
        request.setReviewer(reviewer);
        request.setReviewTime(LocalDateTime.now());
        request.setReviewRemark(remark);

        withdrawRequestRepository.save(request);

        log.info("提现申请已通过 - 申请ID: {}", requestId);
    }

    /**
     * 审核提现申请 - 拒绝
     */
    @Transactional
    public void rejectWithdraw(String requestId, Long reviewerId, String reason) {
        WithdrawRequest request = withdrawRequestRepository.findByRequestIdAndStatusForUpdate(
                requestId, WithdrawRequest.WithdrawStatus.PENDING)
                .orElseThrow(() -> new RuntimeException("提现申请不存在或状态异常"));

        User reviewer = userRepository.findById(reviewerId)
                .orElseThrow(() -> new RuntimeException("审核员不存在"));

        // 解冻余额
        AnchorAccount account = request.getAccount();
        account.cancelWithdraw(request.getAmount());
        anchorAccountRepository.save(account);

        // 更新申请状态
        request.setStatus(WithdrawRequest.WithdrawStatus.REJECTED);
        request.setReviewer(reviewer);
        request.setReviewTime(LocalDateTime.now());
        request.setFailReason(reason);

        withdrawRequestRepository.save(request);

        log.info("提现申请已拒绝 - 申请ID: {}, 原因: {}", requestId, reason);
    }

    /**
     * 确认打款完成
     */
    @Transactional
    public void completeWithdraw(String requestId) {
        WithdrawRequest request = withdrawRequestRepository.findByRequestId(requestId)
                .orElseThrow(() -> new RuntimeException("提现申请不存在"));

        if (request.getStatus() != WithdrawRequest.WithdrawStatus.APPROVED) {
            throw new RuntimeException("申请状态不正确");
        }

        // 更新账户
        AnchorAccount account = request.getAccount();
        account.confirmWithdraw(request.getAmount());
        anchorAccountRepository.save(account);

        // 更新申请状态
        request.setStatus(WithdrawRequest.WithdrawStatus.COMPLETED);
        request.setPayoutTime(LocalDateTime.now());
        request.setCompleteTime(LocalDateTime.now());

        withdrawRequestRepository.save(request);

        log.info("提现已确认完成 - 申请ID: {}", requestId);
    }

    /**
     * 获取待审核提现列表
     */
    public Page<WithdrawRequest> getPendingWithdraws(Pageable pageable) {
        return withdrawRequestRepository.findByStatus(WithdrawRequest.WithdrawStatus.PENDING, pageable);
    }

    /**
     * 获取用户的提现记录
     */
    public Page<WithdrawRequest> getUserWithdraws(Long userId, Pageable pageable) {
        return withdrawRequestRepository.findByUserIdOrderByCreateTimeDesc(userId, pageable);
    }

    /**
     * 获取账户资金流水
     */
    public List<CoinTransaction> getAccountTransactions(Long userId) {
        // Repository 只有分页版本 findByUserId(Long, Pageable)，
        // 用 Pageable.unpaged() 取全量，保持原方法的"返回该用户全部流水"语义
        return coinTransactionRepository.findByUserId(userId, Pageable.unpaged()).getContent();
    }

    /**
     * 生成申请ID
     */
    private String generateRequestId() {
        return "WD" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();
    }
}
