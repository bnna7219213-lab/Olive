package com.gamelive.controller;

import com.gamelive.service.SrsCallbackService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * SRS HTTP Callback 控制器
 * 处理 SRS 服务器的各种回调请求
 */
@RestController
@RequestMapping("/api/srs")
@RequiredArgsConstructor
@Slf4j
public class SrsCallbackController {

    private final SrsCallbackService srsCallbackService;

    /**
     * 推流鉴权回调
     * SRS 在用户开始推流时调用此接口验证权限
     */
    @PostMapping("/publish")
    public ResponseEntity<Map<String, Object>> onPublish(@RequestBody Map<String, Object> data) {
        log.info("SRS publish callback: {}", data);
        return srsCallbackService.handlePublish(data);
    }

    /**
     * 停止推流回调
     * SRS 在用户停止推流时调用
     */
    @PostMapping("/unpublish")
    public ResponseEntity<Map<String, Object>> onUnpublish(@RequestBody Map<String, Object> data) {
        log.info("SRS unpublish callback: {}", data);
        return srsCallbackService.handleUnpublish(data);
    }

    /**
     * 录制完成回调
     * SRS 在录制文件完成后调用，关联游戏战报与录音
     */
    @PostMapping("/dvr")
    public ResponseEntity<Map<String, Object>> onDvr(@RequestBody Map<String, Object> data) {
        log.info("SRS DVR callback: {}", data);
        return srsCallbackService.handleDvr(data);
    }

    /**
     * 连接回调
     */
    @PostMapping("/connect")
    public ResponseEntity<Map<String, Object>> onConnect(@RequestBody Map<String, Object> data) {
        log.info("SRS connect callback: {}", data);
        return ResponseEntity.ok(Map.of("code", 0));
    }

    /**
     * 关闭连接回调
     */
    @PostMapping("/close")
    public ResponseEntity<Map<String, Object>> onClose(@RequestBody Map<String, Object> data) {
        log.info("SRS close callback: {}", data);
        return ResponseEntity.ok(Map.of("code", 0));
    }

    /**
     * 心跳回调
     */
    @PostMapping("/heartbeat")
    public ResponseEntity<Map<String, Object>> onHeartbeat(@RequestBody Map<String, Object> data) {
        return ResponseEntity.ok(Map.of("code", 0));
    }

    /**
     * 获取服务器信息（健康检查）
     */
    @GetMapping("/status")
    public ResponseEntity<Map<String, Object>> getStatus() {
        return ResponseEntity.ok(Map.of(
                "code", 0,
                "server", "GameLive Backend",
                "status", "running"
        ));
    }
}
