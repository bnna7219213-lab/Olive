package com.gamelive.controller;

import com.gamelive.dto.response.ApiResponse;
import com.gamelive.entity.RechargeOrder;
import com.gamelive.entity.RechargePackage;
import com.gamelive.entity.User;
import com.gamelive.security.CustomUserDetailsService;
import com.gamelive.service.PaymentService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 支付控制器
 */
@RestController
@RequestMapping("/api/payment")
@RequiredArgsConstructor
@Slf4j
public class PaymentController {

    private final PaymentService paymentService;
    private final CustomUserDetailsService userDetailsService;

    /**
     * 获取可用充值套餐
     */
    @GetMapping("/packages")
    public ResponseEntity<ApiResponse<List<RechargePackage>>> getPackages() {
        List<RechargePackage> packages = paymentService.getAvailablePackages();
        return ResponseEntity.ok(ApiResponse.success(packages));
    }

    /**
     * 创建支付宝订单 (Web端)
     */
    @PostMapping("/alipay/create")
    public ResponseEntity<ApiResponse<PaymentService.PaymentResult>> createAlipayOrder(
            Authentication authentication,
            @RequestBody Map<String, String> request) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        String packageId = request.get("packageId");
        String returnUrl = request.getOrDefault("returnUrl", "");

        try {
            PaymentService.PaymentResult result = paymentService.createAlipayOrder(user, packageId, returnUrl);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 创建支付宝APP支付订单
     */
    @PostMapping("/alipay/app/create")
    public ResponseEntity<ApiResponse<PaymentService.PaymentResult>> createAlipayAppOrder(
            Authentication authentication,
            @RequestBody Map<String, String> request) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        String packageId = request.get("packageId");

        try {
            PaymentService.PaymentResult result = paymentService.createAlipayAppOrder(user, packageId);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 创建微信支付订单
     */
    @PostMapping("/wechat/create")
    public ResponseEntity<ApiResponse<PaymentService.PaymentResult>> createWechatOrder(
            Authentication authentication,
            @RequestBody Map<String, String> request) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        String packageId = request.get("packageId");
        String clientIp = request.getOrDefault("clientIp", "127.0.0.1");

        try {
            PaymentService.PaymentResult result = paymentService.createWechatOrder(user, packageId, clientIp);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 微信支付APP调起参数
     */
    @GetMapping("/wechat/app-sign/{prepayId}")
    public ResponseEntity<ApiResponse<Map<String, String>>> getWechatAppSignParams(@PathVariable String prepayId) {
        Map<String, String> params = paymentService.generateAppSignParams(prepayId);
        return ResponseEntity.ok(ApiResponse.success(params));
    }

    /**
     * 查询订单状态
     */
    @GetMapping("/order/{orderId}")
    public ResponseEntity<ApiResponse<RechargeOrder>> getOrder(@PathVariable String orderId) {
        RechargeOrder order = paymentService.getOrder(orderId);
        if (order == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(ApiResponse.success(order));
    }

    /**
     * 获取用户充值记录
     */
    @GetMapping("/orders")
    public ResponseEntity<ApiResponse<List<RechargeOrder>>> getUserOrders(
            Authentication authentication,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        
        User user = userDetailsService.loadUserEntityByUsername(authentication.getName());
        List<RechargeOrder> orders = paymentService.getUserOrders(user.getId(), page, size);
        return ResponseEntity.ok(ApiResponse.success(orders));
    }

    /**
     * 取消订单
     */
    @PostMapping("/order/{orderId}/cancel")
    public ResponseEntity<ApiResponse<Void>> cancelOrder(@PathVariable String orderId) {
        boolean success = paymentService.cancelOrder(orderId);
        if (success) {
            return ResponseEntity.ok(ApiResponse.success(null));
        } else {
            return ResponseEntity.badRequest().body(ApiResponse.error("取消失败"));
        }
    }

    // ============ 支付回调接口 ============

    /**
     * 支付宝异步通知
     */
    @PostMapping("/callback/alipay")
    public String alipayNotify(@RequestParam Map<String, String> params) {
        log.info("Alipay callback received: {}", params);
        
        boolean success = paymentService.handleAlipayNotify(params);
        return success ? "success" : "failure";
    }

    /**
     * 微信支付异步通知
     */
    @PostMapping("/callback/wechat")
    public String wechatNotify(
            @RequestBody String body,
            @RequestHeader("Wechatpay-Signature") String signature,
            @RequestHeader("Wechatpay-Serial") String serialNo) {
        
        log.info("WeChat callback received");
        
        boolean success = paymentService.handleWechatNotify(body, signature, serialNo);
        return success ? "<xml><return_code><![CDATA[SUCCESS]]></return_code></xml>" 
                       : "<xml><return_code><![CDATA[FAIL]]></return_code></xml>";
    }
}
