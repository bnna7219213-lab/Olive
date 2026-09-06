package com.gamelive.service;

import com.aliyun.dysmsapi20170525.Client;
import com.aliyun.dysmsapi20170525.models.SendSmsRequest;
import com.aliyun.dysmsapi20170525.models.SendSmsResponse;
import com.aliyun.dysmsapi20170525.models.SendBatchSmsRequest;
import com.aliyun.dysmsapi20170525.models.SendBatchSmsResponse;
import com.aliyun.dysmsapi20170525.models.QuerySendDetailsRequest;
import com.aliyun.dysmsapi20170525.models.QuerySendDetailsResponse;
import com.aliyun.dysmsapi20170525.models.QuerySendDetailsResponseBody;
import com.aliyun.dysmsapi20170525.models.QuerySendDetailsResponseBody.QuerySendDetailsResponseBodySmsSendDetailDTOs;
import com.aliyun.dysmsapi20170525.models.QuerySendDetailsResponseBody.QuerySendDetailsResponseBodySmsSendDetailDTOsSmsSendDetailDTO;
import com.aliyun.teaopenapi.models.Config;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;

import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.TimeUnit;

/**
 * 短信服务 - 支持阿里云短信和模拟模式
 */
@Service
@Slf4j
public class SmsService {

    @Value("${aliyun.sms.access-key-id:}")
    private String accessKeyId;

    @Value("${aliyun.sms.access-key-secret:}")
    private String accessKeySecret;

    @Value("${aliyun.sms.endpoint:dysmsapi.aliyuncs.com}")
    private String endpoint;

    @Value("${aliyun.sms.sign-name:}")
    private String signName;

    @Value("${aliyun.sms.enabled:false}")
    private boolean smsEnabled;

    @Value("${aliyun.sms.template-login-code:}")
    private String templateLoginCode;

    @Value("${aliyun.sms.template-notice:}")
    private String templateNotice;

    private Client smsClient;

    private final RedisTemplate<String, Object> redisTemplate;
    private final ObjectMapper objectMapper;

    // Redis Key 前缀
    private static final String KEY_SMS_CODE = "sms:code:";
    private static final String KEY_SMS_COUNT = "sms:count:";
    private static final String KEY_SMS_BLACKLIST = "sms:blacklist:";

    // 配置
    private static final int CODE_LENGTH = 6;
    private static final int CODE_EXPIRE_MINUTES = 5;
    private static final int MAX_DAILY_SENDS = 10;
    private static final int MAX_HOURLY_SENDS = 5;

    public SmsService(RedisTemplate<String, Object> redisTemplate) {
        this.redisTemplate = redisTemplate;
        this.objectMapper = new ObjectMapper();
    }

    @PostConstruct
    public void init() {
        if (smsEnabled && !accessKeyId.isEmpty()) {
            try {
                Config config = new Config()
                        .setAccessKeyId(accessKeyId)
                        .setAccessKeySecret(accessKeySecret)
                        .setEndpoint(endpoint);
                smsClient = new Client(config);
                log.info("SMS client initialized");
            } catch (Exception e) {
                log.error("Failed to initialize SMS client: {}", e.getMessage());
            }
        } else {
            log.warn("SMS is not configured, running in simulation mode");
        }
    }

    /**
     * 发送登录验证码
     */
    public SmsResult sendLoginCode(String phoneNumber) {
        // 检查是否在黑名单
        if (isBlacklisted(phoneNumber)) {
            return SmsResult.fail("该手机号已被限制发送，请稍后再试");
        }

        // 生成验证码
        String code = generateCode();

        // 保存到 Redis
        String codeKey = KEY_SMS_CODE + phoneNumber;
        redisTemplate.opsForValue().set(codeKey, code, CODE_EXPIRE_MINUTES, TimeUnit.MINUTES);

        // 增加发送次数
        incrementSendCount(phoneNumber);

        if (!smsEnabled || smsClient == null) {
            // 模拟模式 - 直接返回成功
            log.info("[SIMULATION] Login code for {}: {}", phoneNumber, code);
            return SmsResult.success()
                    .setCode(code)
                    .setMessage("验证码已发送（模拟模式）")
                    .setSimulated(true);
        }

        try {
            SendSmsRequest request = new SendSmsRequest()
                    .setPhoneNumbers(phoneNumber)
                    .setSignName(signName)
                    .setTemplateCode(templateLoginCode)
                    .setTemplateParam(objectMapper.writeValueAsString(Map.of("code", code)));

            SendSmsResponse response = smsClient.sendSms(request);

            if ("OK".equals(response.getBody().getCode())) {
                log.info("SMS sent successfully: phone={}, requestId={}", 
                        maskPhone(phoneNumber), response.getBody().getRequestId());
                return SmsResult.success()
                        .setRequestId(response.getBody().getRequestId())
                        .setMessage("验证码已发送");
            } else {
                log.error("SMS send failed: phone={}, code={}, message={}", 
                        maskPhone(phoneNumber), response.getBody().getCode(), response.getBody().getMessage());
                return SmsResult.fail("发送失败: " + response.getBody().getMessage());
            }

        } catch (Exception e) {
            log.error("Failed to send SMS: {}", e.getMessage(), e);
            return SmsResult.fail("发送失败: " + e.getMessage());
        }
    }

    /**
     * 发送通知短信
     */
    public SmsResult sendNotice(String phoneNumber, String templateCode, Map<String, String> params) {
        if (!smsEnabled || smsClient == null) {
            log.info("[SIMULATION] Notice for {}: {}", phoneNumber, params);
            return SmsResult.success().setSimulated(true);
        }

        try {
            ObjectNode templateParam = objectMapper.createObjectNode();
            params.forEach(templateParam::put);

            SendSmsRequest request = new SendSmsRequest()
                    .setPhoneNumbers(phoneNumber)
                    .setSignName(signName)
                    .setTemplateCode(templateCode)
                    .setTemplateParam(templateParam.toString());

            SendSmsResponse response = smsClient.sendSms(request);

            if ("OK".equals(response.getBody().getCode())) {
                return SmsResult.success().setRequestId(response.getBody().getRequestId());
            } else {
                return SmsResult.fail(response.getBody().getMessage());
            }

        } catch (Exception e) {
            log.error("Failed to send notice SMS: {}", e.getMessage(), e);
            return SmsResult.fail(e.getMessage());
        }
    }

    /**
     * 批量发送短信
     */
    public List<SmsResult> sendBatchSms(List<String> phoneNumbers, String templateCode, 
                                         Map<String, Map<String, String>> paramsMap) {
        List<SmsResult> results = new ArrayList<>();

        if (!smsEnabled || smsClient == null) {
            phoneNumbers.forEach(phone -> 
                results.add(SmsResult.success().setSimulated(true)));
            return results;
        }

        try {
            StringBuilder phoneString = new StringBuilder();
            StringBuilder templateParamString = new StringBuilder();

            for (int i = 0; i < phoneNumbers.size(); i++) {
                if (i > 0) {
                    phoneString.append(",");
                    templateParamString.append(",");
                }
                phoneString.append(phoneNumbers.get(i));
                
                ObjectNode node = objectMapper.createObjectNode();
                paramsMap.getOrDefault(phoneNumbers.get(i), Map.of())
                        .forEach(node::put);
                templateParamString.append(node.toString());
            }

            SendBatchSmsRequest request = new SendBatchSmsRequest()
                    .setPhoneNumberJson("[" + phoneString + "]")
                    .setSignNameJson("[\"" + signName + "\"]")
                    .setTemplateCode(templateCode)
                    .setTemplateParamJson("[" + templateParamString + "]");

            SendBatchSmsResponse response = smsClient.sendBatchSms(request);

            if ("OK".equals(response.getBody().getCode())) {
                phoneNumbers.forEach(phone -> 
                    results.add(SmsResult.success().setRequestId(response.getBody().getRequestId())));
            } else {
                phoneNumbers.forEach(phone -> 
                    results.add(SmsResult.fail(response.getBody().getMessage())));
            }

        } catch (Exception e) {
            log.error("Failed to send batch SMS: {}", e.getMessage(), e);
            phoneNumbers.forEach(phone -> 
                results.add(SmsResult.fail(e.getMessage())));
        }

        return results;
    }

    /**
     * 验证验证码
     */
    public VerifyResult verifyCode(String phoneNumber, String code) {
        // 检查是否在黑名单
        if (isBlacklisted(phoneNumber)) {
            return VerifyResult.fail("验证失败次数过多，请稍后再试");
        }

        String codeKey = KEY_SMS_CODE + phoneNumber;
        String storedCode = (String) redisTemplate.opsForValue().get(codeKey);

        if (storedCode == null) {
            return VerifyResult.fail("验证码已过期，请重新获取");
        }

        if (!storedCode.equalsIgnoreCase(code)) {
            // 增加失败次数
            String failCountKey = "sms:fail:" + phoneNumber;
            Long failCount = redisTemplate.opsForValue().increment(failCountKey);
            redisTemplate.expire(failCountKey, 24, TimeUnit.HOURS);

            if (failCount != null && failCount >= 5) {
                // 失败5次后拉黑
                addToBlacklist(phoneNumber);
                redisTemplate.delete(codeKey);
                return VerifyResult.fail("验证失败次数过多，该手机号已被限制");
            }

            return VerifyResult.fail("验证码错误");
        }

        // 验证成功后删除验证码
        redisTemplate.delete(codeKey);
        
        // 清除失败计数
        String failCountKey = "sms:fail:" + phoneNumber;
        redisTemplate.delete(failCountKey);

        return VerifyResult.success();
    }

    /**
     * 查询发送记录
     */
    public SmsSendDetail querySendDetail(String bizId) {
        if (!smsEnabled || smsClient == null) {
            return SmsSendDetail.builder()
                    .bizId(bizId)
                    .status("SUCCESS")
                    .simulated(true)
                    .build();
        }

        try {
            QuerySendDetailsRequest request = new QuerySendDetailsRequest()
                    .setBizId(bizId)
                    .setPhoneNumber("13800138000")
                    .setSendDate(LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMdd")))
                    .setPageSize(1L)
                    .setCurrentPage(1L);

            QuerySendDetailsResponse response = smsClient.querySendDetails(request);

            // body.smsSendDetailDTOs 是包装对象，真正的列表在其 smsSendDetailDTO 字段里
            QuerySendDetailsResponseBodySmsSendDetailDTOs detailDTOs = response.getBody().getSmsSendDetailDTOs();
            List<QuerySendDetailsResponseBodySmsSendDetailDTOsSmsSendDetailDTO> detailList =
                    detailDTOs != null ? detailDTOs.getSmsSendDetailDTO() : null;
            if (detailList != null && !detailList.isEmpty()) {
                QuerySendDetailsResponseBodySmsSendDetailDTOsSmsSendDetailDTO dto = detailList.get(0);
                return SmsSendDetail.builder()
                        .bizId(dto.getOutId())
                        .status(dto.getSendStatus() != null && dto.getSendStatus().intValue() == 3
                                ? "SUCCESS" : "FAILED")
                        .sendTime(dto.getSendDate())
                        .receiveTime(dto.getReceiveDate())
                        .build();
            }

        } catch (Exception e) {
            log.error("Failed to query send detail: {}", e.getMessage(), e);
        }

        return null;
    }

    // ============ 私有辅助方法 ============

    /**
     * 生成验证码
     */
    private String generateCode() {
        Random random = new Random();
        StringBuilder code = new StringBuilder();
        for (int i = 0; i < CODE_LENGTH; i++) {
            code.append(random.nextInt(10));
        }
        return code.toString();
    }

    /**
     * 增加发送次数
     */
    private void incrementSendCount(String phoneNumber) {
        String dailyKey = KEY_SMS_COUNT + phoneNumber + ":daily";
        String hourlyKey = KEY_SMS_COUNT + phoneNumber + ":hourly";

        // 每日计数
        redisTemplate.opsForValue().increment(dailyKey);
        redisTemplate.expire(dailyKey, getSecondsUntilMidnight(), TimeUnit.SECONDS);

        // 每小时计数
        redisTemplate.opsForValue().increment(hourlyKey);
        redisTemplate.expire(hourlyKey, 3600, TimeUnit.SECONDS);
    }

    /**
     * 检查发送频率限制
     */
    public boolean isRateLimited(String phoneNumber) {
        String hourlyKey = KEY_SMS_COUNT + phoneNumber + ":hourly";
        String dailyKey = KEY_SMS_COUNT + phoneNumber + ":daily";

        Long hourlyCount = getCount(hourlyKey);
        Long dailyCount = getCount(dailyKey);

        return hourlyCount >= MAX_HOURLY_SENDS || dailyCount >= MAX_DAILY_SENDS;
    }

    private Long getCount(String key) {
        Object count = redisTemplate.opsForValue().get(key);
        if (count instanceof Integer) {
            return ((Integer) count).longValue();
        } else if (count instanceof Long) {
            return (Long) count;
        }
        return 0L;
    }

    /**
     * 获取到午夜剩余秒数
     */
    private long getSecondsUntilMidnight() {
        LocalDateTime now = LocalDateTime.now();
        LocalDateTime midnight = now.toLocalDate().plusDays(1).atStartOfDay();
        return java.time.Duration.between(now, midnight).getSeconds();
    }

    /**
     * 是否在黑名单
     */
    private boolean isBlacklisted(String phoneNumber) {
        String key = KEY_SMS_BLACKLIST + phoneNumber;
        return Boolean.TRUE.equals(redisTemplate.hasKey(key));
    }

    /**
     * 添加到黑名单
     */
    private void addToBlacklist(String phoneNumber) {
        String key = KEY_SMS_BLACKLIST + phoneNumber;
        redisTemplate.opsForValue().set(key, "1", 24, TimeUnit.HOURS);
        log.warn("Phone number added to blacklist: {}", maskPhone(phoneNumber));
    }

    /**
     * 手机号脱敏
     */
    private String maskPhone(String phone) {
        if (phone == null || phone.length() < 11) {
            return phone;
        }
        return phone.substring(0, 3) + "****" + phone.substring(7);
    }

    // ============ 内部类 ============

    /**
     * 短信发送结果
     */
    @lombok.Data
    @lombok.Builder
    public static class SmsResult {
        private boolean success;
        private String code;
        private String requestId;
        private String message;
        private boolean simulated;

        public static SmsResult success() {
            return SmsResult.builder().success(true).message("发送成功").build();
        }

        public static SmsResult fail(String message) {
            return SmsResult.builder().success(false).message(message).build();
        }

        public SmsResult setCode(String code) {
            this.code = code;
            return this;
        }

        public SmsResult setRequestId(String requestId) {
            this.requestId = requestId;
            return this;
        }

        public SmsResult setMessage(String message) {
            this.message = message;
            return this;
        }

        public SmsResult setSimulated(boolean simulated) {
            this.simulated = simulated;
            return this;
        }
    }

    /**
     * 验证码验证结果
     */
    @lombok.Data
    @lombok.Builder
    public static class VerifyResult {
        private boolean success;
        private String message;

        public static VerifyResult success() {
            return VerifyResult.builder().success(true).build();
        }

        public static VerifyResult fail(String message) {
            return VerifyResult.builder().success(false).message(message).build();
        }
    }

    /**
     * 发送详情
     */
    @lombok.Data
    @lombok.Builder
    public static class SmsSendDetail {
        private String bizId;
        private String status;
        private String sendTime;
        private String receiveTime;
        private boolean simulated;
    }
}
