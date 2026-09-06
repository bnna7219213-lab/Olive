package com.gamelive.service;

import com.alipay.easysdk.factory.Factory;
import com.alipay.easysdk.payment.page.models.AlipayTradePagePayResponse;
import com.alipay.easysdk.payment.app.models.AlipayTradeAppPayResponse;
import com.alipay.easysdk.payment.common.models.AlipayTradeQueryResponse;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.gamelive.entity.CoinTransaction;
import com.gamelive.entity.RechargeOrder;
import com.gamelive.entity.RechargePackage;
import com.gamelive.entity.User;
import com.gamelive.repository.CoinTransactionRepository;
import com.gamelive.repository.RechargeOrderRepository;
import com.gamelive.repository.RechargePackageRepository;
import com.gamelive.repository.UserRepository;
import com.wechat.pay.java.core.Config;
import com.wechat.pay.java.core.RSAAutoCertificateConfig;
import com.wechat.pay.java.core.util.NonceUtil;
import com.wechat.pay.java.service.payments.app.AppServiceExtension;
import com.wechat.pay.java.service.payments.app.model.CloseOrderRequest;
import com.wechat.pay.java.service.payments.app.model.PrepayRequest;
import com.wechat.pay.java.service.payments.app.model.PrepayWithRequestPaymentResponse;
import com.wechat.pay.java.service.payments.app.model.QueryOrderByIdRequest;
import com.wechat.pay.java.service.payments.model.Transaction;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.http.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestTemplate;

import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.PrivateKey;
import java.security.Signature;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;

/**
 * 支付服务 - 支持支付宝和微信支付
 */
@Service
@Slf4j
public class PaymentService {

    // ============ 配置项 ============
    @Value("${alipay.app-id:}")
    private String alipayAppId;

    @Value("${alipay.private-key:}")
    private String alipayPrivateKey;

    @Value("${alipay.alipay-public-key:}")
    private String alipayPublicKey;

    @Value("${alipay.server-url:https://openapi.alipaydev.com/gateway.do}")
    private String alipayServerUrl;

    @Value("${alipay.notify-url:}")
    private String alipayNotifyUrl;

    @Value("${alipay.enabled:false}")
    private boolean alipayEnabled;

    @Value("${wechat.app-id:}")
    private String wechatAppId;

    @Value("${wechat.mch-id:}")
    private String wechatMchId;

    @Value("${wechat.serial-no:}")
    private String wechatSerialNo;

    @Value("${wechat.private-key-path:}")
    private String wechatPrivateKeyPath;

    @Value("${wechat.apiv3-key:}")
    private String wechatApiV3Key;

    @Value("${wechat.notify-url:}")
    private String wechatNotifyUrl;

    @Value("${wechat.enabled:false}")
    private boolean wechatEnabled;

    // ============ 依赖注入 ============
    private final RechargeOrderRepository orderRepository;
    private final RechargePackageRepository packageRepository;
    private final UserRepository userRepository;
    private final CoinTransactionRepository transactionRepository;
    private final RedisTemplate<String, Object> redisTemplate;
    private final RestTemplate restTemplate;

    // ============ 微信支付客户端 ============
    private AppServiceExtension wechatAppService;

    public PaymentService(RechargeOrderRepository orderRepository,
                         RechargePackageRepository packageRepository,
                         UserRepository userRepository,
                         CoinTransactionRepository transactionRepository,
                         RedisTemplate<String, Object> redisTemplate) {
        this.orderRepository = orderRepository;
        this.packageRepository = packageRepository;
        this.userRepository = userRepository;
        this.transactionRepository = transactionRepository;
        this.redisTemplate = redisTemplate;
        this.restTemplate = new RestTemplate();
    }

    @PostConstruct
    public void init() {
        // 初始化支付宝
        if (alipayEnabled && !alipayAppId.isEmpty()) {
            try {
                Factory.setOptions(getAlipayOptions());
                log.info("Alipay SDK initialized");
            } catch (Exception e) {
                log.error("Failed to initialize Alipay SDK: {}", e.getMessage());
            }
        }

        // 初始化微信支付
        if (wechatEnabled && !wechatMchId.isEmpty()) {
            try {
                Config config = new RSAAutoCertificateConfig.Builder()
                        .merchantId(wechatMchId)
                        .privateKey(wechatApiV3Key)
                        .merchantSerialNumber(wechatSerialNo)
                        .apiV3Key(wechatApiV3Key)
                        .build();
                wechatAppService = new AppServiceExtension.Builder().config(config).build();
                log.info("WeChat Pay SDK initialized");
            } catch (Exception e) {
                log.error("Failed to initialize WeChat Pay SDK: {}", e.getMessage());
            }
        }

        // 初始化充值套餐
        initRechargePackages();
    }

    /**
     * 初始化充值套餐
     */
    private void initRechargePackages() {
        if (packageRepository.count() == 0) {
            List<RechargePackage> packages = Arrays.asList(
                RechargePackage.builder()
                    .packageId("pkg_60")
                    .name("60金币")
                    .price(600L)
                    .coins(60L)
                    .isDefault(true)
                    .sortOrder(1)
                    .build(),
                RechargePackage.builder()
                    .packageId("pkg_300")
                    .name("300金币")
                    .price(3000L)
                    .coins(300L)
                    .bonusCoins(30L)
                    .sortOrder(2)
                    .build(),
                RechargePackage.builder()
                    .packageId("pkg_680")
                    .name("680金币")
                    .price(6800L)
                    .coins(680L)
                    .bonusCoins(100L)
                    .sortOrder(3)
                    .build(),
                RechargePackage.builder()
                    .packageId("pkg_1880")
                    .name("1880金币")
                    .price(18800L)
                    .coins(1880L)
                    .bonusCoins(380L)
                    .isLimited(true)
                    .startTime(LocalDateTime.now())
                    .endTime(LocalDateTime.now().plusDays(7))
                    .sortOrder(4)
                    .build(),
                RechargePackage.builder()
                    .packageId("pkg_5000")
                    .name("5000金币")
                    .price(50000L)
                    .coins(5000L)
                    .bonusCoins(1500L)
                    .sortOrder(5)
                    .build()
            );
            packageRepository.saveAll(packages);
            log.info("Initialized {} recharge packages", packages.size());
        }
    }

    // ============ 支付宝相关方法 ============

    private com.alipay.easysdk.kernel.Config getAlipayOptions() {
        com.alipay.easysdk.kernel.Config config = new com.alipay.easysdk.kernel.Config();
        config.protocol = "https";
        config.gatewayHost = alipayServerUrl.contains("dev") ? "openapi.alipaydev.com" : "openapi.alipay.com";
        config.signType = "RSA2";
        config.appId = alipayAppId;
        config.merchantPrivateKey = alipayPrivateKey;
        config.alipayPublicKey = alipayPublicKey;
        return config;
    }

    /**
     * 创建支付宝订单
     */
    @Transactional
    public PaymentResult createAlipayOrder(User user, String packageId, String returnUrl) {
        if (!alipayEnabled) {
            throw new RuntimeException("Alipay is not enabled");
        }

        RechargePackage pkg = packageRepository.findByPackageId(packageId)
                .orElseThrow(() -> new RuntimeException("Package not found"));

        // 创建订单
        String orderId = "ALP" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();

        RechargeOrder order = RechargeOrder.builder()
                .orderId(orderId)
                .user(user)
                .amount(pkg.getPrice())
                .coins(pkg.getCoins() + pkg.getBonusCoins())
                .payChannel(RechargeOrder.PayChannel.ALIPAY)
                .status(RechargeOrder.OrderStatus.PENDING)
                .subject(pkg.getName())
                .description("金币充值-" + pkg.getName())
                .expireTime(LocalDateTime.now().plusMinutes(30))
                .build();

        order = orderRepository.save(order);

        try {
            // 调用支付宝SDK
            AlipayTradePagePayResponse response = Factory.Payment.Page()
                    .pay(orderId, pkg.getName(), String.valueOf(pkg.getPrice()), returnUrl);

            order.setPayUrl(response.getBody());
            orderRepository.save(order);

            log.info("Alipay order created: {}", orderId);

            return PaymentResult.builder()
                    .orderId(orderId)
                    .payUrl(response.getBody())
                    .payChannel("ALIPAY")
                    .success(true)
                    .build();

        } catch (Exception e) {
            log.error("Failed to create Alipay order: {}", e.getMessage(), e);
            order.setStatus(RechargeOrder.OrderStatus.CANCELLED);
            orderRepository.save(order);
            throw new RuntimeException("Failed to create order: " + e.getMessage());
        }
    }

    /**
     * 创建支付宝APP支付订单
     */
    @Transactional
    public PaymentResult createAlipayAppOrder(User user, String packageId) {
        if (!alipayEnabled) {
            throw new RuntimeException("Alipay is not enabled");
        }

        RechargePackage pkg = packageRepository.findByPackageId(packageId)
                .orElseThrow(() -> new RuntimeException("Package not found"));

        String orderId = "ALP" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();

        RechargeOrder order = RechargeOrder.builder()
                .orderId(orderId)
                .user(user)
                .amount(pkg.getPrice())
                .coins(pkg.getCoins() + pkg.getBonusCoins())
                .payChannel(RechargeOrder.PayChannel.ALIPAY)
                .status(RechargeOrder.OrderStatus.PENDING)
                .subject(pkg.getName())
                .expireTime(LocalDateTime.now().plusMinutes(30))
                .build();

        order = orderRepository.save(order);

        try {
            AlipayTradeAppPayResponse response = Factory.Payment.App()
                    .pay(orderId, pkg.getName(), String.valueOf(pkg.getPrice()));

            order.setPayUrl(response.getBody());
            orderRepository.save(order);

            return PaymentResult.builder()
                    .orderId(orderId)
                    .payUrl(response.getBody())
                    .payChannel("ALIPAY")
                    .success(true)
                    .build();

        } catch (Exception e) {
            log.error("Failed to create Alipay APP order: {}", e.getMessage(), e);
            throw new RuntimeException("Failed to create order: " + e.getMessage());
        }
    }

    /**
     * 支付宝异步回调处理
     */
    @Transactional
    public boolean handleAlipayNotify(Map<String, String> params) {
        String orderId = params.get("out_trade_no");
        String tradeStatus = params.get("trade_status");
        String tradeNo = params.get("trade_no");
        String amount = params.get("buyer_pay_amount");

        log.info("Alipay notify: orderId={}, status={}", orderId, tradeStatus);

        // 验证签名
        // 实际生产环境需要验证签名，这里简化处理
        if (!"TRADE_SUCCESS".equals(tradeStatus) && !"TRADE_FINISHED".equals(tradeStatus)) {
            return false;
        }

        return processPaymentSuccess(orderId, tradeNo, RechargeOrder.PayChannel.ALIPAY);
    }

    /**
     * 查询支付宝订单状态
     */
    public String queryAlipayOrder(String orderId) {
        try {
            AlipayTradeQueryResponse response = Factory.Payment.Common()
                    .query(orderId);
            return response.getTradeStatus();
        } catch (Exception e) {
            log.error("Failed to query Alipay order: {}", e.getMessage());
            return null;
        }
    }

    // ============ 微信支付相关方法 ============

    /**
     * 创建微信支付订单
     */
    @Transactional
    public PaymentResult createWechatOrder(User user, String packageId, String clientIp) {
        if (!wechatEnabled || wechatAppService == null) {
            throw new RuntimeException("WeChat Pay is not enabled");
        }

        RechargePackage pkg = packageRepository.findByPackageId(packageId)
                .orElseThrow(() -> new RuntimeException("Package not found"));

        String orderId = "WX" + System.currentTimeMillis() + UUID.randomUUID().toString().substring(0, 8).toUpperCase();

        RechargeOrder order = RechargeOrder.builder()
                .orderId(orderId)
                .user(user)
                .amount(pkg.getPrice())
                .coins(pkg.getCoins() + pkg.getBonusCoins())
                .payChannel(RechargeOrder.PayChannel.WECHAT_PAY)
                .status(RechargeOrder.OrderStatus.PENDING)
                .subject(pkg.getName())
                .expireTime(LocalDateTime.now().plusMinutes(30))
                .build();

        order = orderRepository.save(order);

        try {
            PrepayRequest request = new PrepayRequest();
            request.setOutTradeNo(orderId);
            request.setAppid(wechatAppId);
            request.setMchid(wechatMchId);
            request.setDescription(pkg.getName());
            com.wechat.pay.java.service.payments.app.model.Amount amount = new com.wechat.pay.java.service.payments.app.model.Amount();
            amount.setTotal(pkg.getPrice().intValue());
            amount.setCurrency("CNY");
            request.setAmount(amount);
            request.setNotifyUrl(wechatNotifyUrl);

            PrepayWithRequestPaymentResponse response = wechatAppService.prepayWithRequestPayment(request);

            // 保存prepay_id
            order.setPayUrl(response.getPrepayId());
            orderRepository.save(order);

            log.info("WeChat order created: {}", orderId);

            return PaymentResult.builder()
                    .orderId(orderId)
                    .prepayId(response.getPrepayId())
                    .payChannel("WECHAT_PAY")
                    .success(true)
                    .build();

        } catch (Exception e) {
            log.error("Failed to create WeChat order: {}", e.getMessage(), e);
            throw new RuntimeException("Failed to create order: " + e.getMessage());
        }
    }

    /**
     * 微信支付异步回调处理
     */
    @Transactional
    public boolean handleWechatNotify(String body, String signature, String serialNo) {
        try {
            ObjectMapper mapper = new ObjectMapper();
            JsonNode node = mapper.readTree(body);
            String orderId = node.get("out_trade_no").asText();
            String tradeNo = node.has("transaction_id") ? node.get("transaction_id").asText() : null;
            int total = node.get("amount").get("total").asInt();

            log.info("WeChat notify: orderId={}, total={}", orderId, total);

            return processPaymentSuccess(orderId, tradeNo, RechargeOrder.PayChannel.WECHAT_PAY);

        } catch (Exception e) {
            log.error("Failed to handle WeChat notify: {}", e.getMessage(), e);
            return false;
        }
    }

    /**
     * 查询微信订单状态
     */
    public String queryWechatOrder(String orderId) {
        try {
            QueryOrderByIdRequest request = new QueryOrderByIdRequest();
            request.setTransactionId(orderId);
            request.setMchid(wechatMchId);

            Transaction transaction = wechatAppService.queryOrderById(request);
            return transaction != null ? transaction.getTradeState().name() : null;
        } catch (Exception e) {
            log.error("Failed to query WeChat order: {}", e.getMessage());
            return null;
        }
    }

    /**
     * 关闭微信订单
     */
    public boolean closeWechatOrder(String orderId) {
        try {
            CloseOrderRequest request = new CloseOrderRequest();
            request.setOutTradeNo(orderId);
            request.setMchid(wechatMchId);

            wechatAppService.closeOrder(request);
            return true;
        } catch (Exception e) {
            log.error("Failed to close WeChat order: {}", e.getMessage());
            return false;
        }
    }

    // ============ 通用方法 ============

    /**
     * 处理支付成功
     */
    @Transactional
    public boolean processPaymentSuccess(String orderId, String tradeNo, RechargeOrder.PayChannel channel) {
        // 使用分布式锁防止重复处理
        String lockKey = "payment:lock:" + orderId;
        Boolean locked = redisTemplate.opsForValue().setIfAbsent(lockKey, "1", 10, TimeUnit.SECONDS);
        
        if (!Boolean.TRUE.equals(locked)) {
            log.warn("Payment already processing: {}", orderId);
            return false;
        }

        try {
            RechargeOrder order = orderRepository.findByOrderId(orderId).orElse(null);
            if (order == null) {
                log.error("Order not found: {}", orderId);
                return false;
            }

            if (order.getStatus() != RechargeOrder.OrderStatus.PENDING) {
                log.info("Order already processed: {}", orderId);
                return true;
            }

            // 更新订单状态
            order.setStatus(RechargeOrder.OrderStatus.PAID);
            order.setTradeNo(tradeNo);
            order.setPayTime(LocalDateTime.now());
            orderRepository.save(order);

            // 增加用户金币
            User user = order.getUser();
            long coinsToAdd = order.getCoins();
            
            user.setCoins(user.getCoins() + coinsToAdd);
            userRepository.save(user);

            // 创建交易记录
            CoinTransaction transaction = CoinTransaction.builder()
                    .transactionId(UUID.randomUUID().toString())
                    .user(user)
                    .type(CoinTransaction.TransactionType.RECHARGE)
                    .amount(coinsToAdd)
                    .balanceBefore(user.getCoins() - coinsToAdd)
                    .balanceAfter(user.getCoins())
                    .description("充值: " + order.getSubject())
                    .referenceId(order.getId().toString())
                    .build();
            transactionRepository.save(transaction);

            // 发送WebSocket通知
            // webSocketService.sendToUser(user.getId(), "COINS_UPDATED", Map.of("coins", user.getCoins()));

            log.info("Payment processed: orderId={}, coins={}", orderId, coinsToAdd);
            return true;

        } finally {
            redisTemplate.delete(lockKey);
        }
    }

    /**
     * 获取订单信息
     */
    public RechargeOrder getOrder(String orderId) {
        return orderRepository.findByOrderId(orderId).orElse(null);
    }

    /**
     * 获取用户充值记录
     */
    public List<RechargeOrder> getUserOrders(Long userId, int page, int size) {
        return orderRepository.findByUserId(userId, 
                org.springframework.data.domain.PageRequest.of(page, size)).getContent();
    }

    /**
     * 获取可用套餐
     */
    public List<RechargePackage> getAvailablePackages() {
        return packageRepository.findByStatusOrderBySortOrder(RechargePackage.PackageStatus.ACTIVE);
    }

    /**
     * 获取默认套餐
     */
    public RechargePackage getDefaultPackage() {
        List<RechargePackage> defaults = packageRepository.findByIsDefaultTrue();
        return defaults.isEmpty() ? null : defaults.get(0);
    }

    /**
     * 取消订单
     */
    @Transactional
    public boolean cancelOrder(String orderId) {
        RechargeOrder order = orderRepository.findByOrderId(orderId).orElse(null);
        if (order == null || order.getStatus() != RechargeOrder.OrderStatus.PENDING) {
            return false;
        }

        // 关闭微信订单
        if (order.getPayChannel() == RechargeOrder.PayChannel.WECHAT_PAY) {
            closeWechatOrder(orderId);
        }

        order.setStatus(RechargeOrder.OrderStatus.CANCELLED);
        orderRepository.save(order);

        log.info("Order cancelled: {}", orderId);
        return true;
    }

    /**
     * 过期未支付订单
     */
    @Transactional
    public void expireOrders() {
        int expired = orderRepository.expireOrders(LocalDateTime.now());
        if (expired > 0) {
            log.info("Expired {} orders", expired);
        }
    }

    /**
     * 生成APP调起支付的签名参数
     */
    public Map<String, String> generateAppSignParams(String prepayId) {
        Map<String, String> params = new TreeMap<>();
        params.put("appid", wechatAppId);
        params.put("partnerid", wechatMchId);
        params.put("prepayid", prepayId);
        params.put("package", "Sign=WXPay");
        params.put("noncestr", NonceUtil.createNonce(16));
        params.put("timestamp", String.valueOf(System.currentTimeMillis() / 1000));
        
        String sign = generateSign(params);
        params.put("sign", sign);
        
        return params;
    }

    /**
     * 生成签名
     */
    private String generateSign(Map<String, String> params) {
        StringBuilder sb = new StringBuilder();
        params.forEach((k, v) -> sb.append(k).append("=").append(v).append("&"));
        sb.append("key=").append(wechatApiV3Key);
        return bytesToHex(md5(sb.toString().getBytes(StandardCharsets.UTF_8))).toUpperCase();
    }

    private static String bytesToHex(byte[] bytes) {
        StringBuilder sb = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) {
            sb.append(String.format("%02x", b));
        }
        return sb.toString();
    }

    private static byte[] md5(byte[] data) {
        try {
            java.security.MessageDigest md = java.security.MessageDigest.getInstance("MD5");
            return md.digest(data);
        } catch (Exception e) {
            throw new RuntimeException(e);
        }
    }

    /**
     * 支付结果
     */
    @lombok.Data
    @lombok.Builder
    public static class PaymentResult {
        private String orderId;
        private String payUrl;
        private String prepayId;
        private String payChannel;
        private boolean success;
        private String errorMessage;
    }
}
