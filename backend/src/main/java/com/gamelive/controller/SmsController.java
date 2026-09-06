package com.gamelive.controller;

import com.gamelive.dto.response.ApiResponse;
import com.gamelive.service.SmsService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 短信控制器
 */
@RestController
@RequestMapping("/api/sms")
@RequiredArgsConstructor
@Slf4j
public class SmsController {

    private final SmsService smsService;

    /**
     * 发送登录验证码
     */
    @PostMapping("/send-login-code")
    public ApiResponse<SmsService.SmsResult> sendLoginCode(@RequestBody Map<String, String> request) {
        String phoneNumber = request.get("phone");
        
        if (phoneNumber == null || phoneNumber.isEmpty()) {
            return ApiResponse.error(400, "手机号不能为空");
        }

        // 验证手机号格式
        if (!isValidPhone(phoneNumber)) {
            return ApiResponse.error(400, "手机号格式不正确");
        }

        // 检查频率限制
        if (smsService.isRateLimited(phoneNumber)) {
            return ApiResponse.error(429, "发送太频繁，请稍后再试");
        }

        SmsService.SmsResult result = smsService.sendLoginCode(phoneNumber);
        
        if (result.isSuccess()) {
            return ApiResponse.success(result);
        } else {
            return ApiResponse.error(result.getMessage());
        }
    }

    /**
     * 验证登录验证码
     */
    @PostMapping("/verify-login-code")
    public ApiResponse<SmsService.VerifyResult> verifyLoginCode(@RequestBody Map<String, String> request) {
        String phoneNumber = request.get("phone");
        String code = request.get("code");

        if (phoneNumber == null || code == null) {
            return ApiResponse.error(400, "参数不完整");
        }

        SmsService.VerifyResult result = smsService.verifyCode(phoneNumber, code);
        
        if (result.isSuccess()) {
            return ApiResponse.success(result);
        } else {
            return ApiResponse.error(result.getMessage());
        }
    }

    /**
     * 验证手机号格式
     */
    private boolean isValidPhone(String phone) {
        // 中国大陆手机号格式
        return phone != null && phone.matches("^1[3-9]\\d{9}$");
    }
}
