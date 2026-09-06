package com.gamelive.service;

import com.gamelive.entity.Room;
import com.gamelive.repository.RoomRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.File;
import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

/**
 * SRS 回调服务
 * 处理来自 SRS 的各种回调请求
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class SrsCallbackService {

    private final RoomRepository roomRepository;
    private final RedisTemplate<String, Object> redisTemplate;
    private final StorageService storageService;
    private final GameSessionService gameSessionService;

    @Value("${srs.secret}")
    private String srsSecret;

    @Value("${file.audio-dir:./recordings}")
    private String localRecordingDir;

    private static final String ROOM_STREAM_KEY = "room:stream:";
    private static final String ROOM_ONLINE_KEY = "room:online:";

    /**
     * 处理推流鉴权
     * "门卫"功能：验证用户是否有权限推流
     */
    @Transactional
    public ResponseEntity<Map<String, Object>> handlePublish(Map<String, Object> data) {
        String action = (String) data.get("action");
        String streamKey = (String) data.get("stream_key");
        String token = (String) data.get("token");
        String clientId = (String) data.get("client_id");
        String ip = (String) data.get("ip");

        log.info("Publish request - stream: {}, token: {}, ip: {}", streamKey, token, ip);

        // 验证 SRS Secret
        if (!validateSrsSecret(data)) {
            log.warn("Invalid SRS secret from ip: {}", ip);
            return deny("Invalid secret");
        }

        // 解析 stream_key 格式: roomId_streamKey 或 roomId_userId_streamKey
        if (streamKey == null || streamKey.isEmpty()) {
            return deny("Stream key is required");
        }

        String[] parts = streamKey.split("_");
        if (parts.length < 2) {
            return deny("Invalid stream key format");
        }

        String roomId = parts[0];
        String actualStreamKey = parts[1];

        // 验证房间是否存在
        Room room = roomRepository.findByRoomId(roomId).orElse(null);
        if (room == null) {
            log.warn("Room not found: {}", roomId);
            return deny("Room not found");
        }

        // 验证推流密钥是否匹配
        // 实际应用中应该从数据库获取主播的推流密钥
        // 这里简化处理，实际应该比对数据库中的 stream_key
        if (!isValidStreamKey(roomId, actualStreamKey)) {
            log.warn("Invalid stream key for room: {}", roomId);
            return deny("Invalid stream key");
        }

        // 记录推流信息到 Redis
        String streamInfoKey = ROOM_STREAM_KEY + roomId;
        Map<String, Object> streamInfo = new HashMap<>();
        streamInfo.put("clientId", clientId);
        streamInfo.put("ip", ip);
        streamInfo.put("startTime", System.currentTimeMillis());
        streamInfo.put("streamKey", actualStreamKey);
        redisTemplate.opsForHash().putAll(streamInfoKey, streamInfo);
        redisTemplate.expire(streamInfoKey, 24, TimeUnit.HOURS);

        // 更新房间状态为直播中
        room.setStatus(Room.RoomStatus.LIVE);
        roomRepository.save(room);

        log.info("Publish allowed for room: {}", roomId);

        // 返回允许推流的响应
        Map<String, Object> response = new HashMap<>();
        response.put("code", 0);
        response.put("action", "publish");
        response.put("stream_id", streamKey);

        return ResponseEntity.ok(response);
    }

    /**
     * 处理停止推流
     */
    @Transactional
    public ResponseEntity<Map<String, Object>> handleUnpublish(Map<String, Object> data) {
        String streamKey = (String) data.get("stream_key");
        String clientId = (String) data.get("client_id");

        log.info("Unpublish - stream: {}, client: {}", streamKey, clientId);

        if (streamKey != null && streamKey.contains("_")) {
            String roomId = streamKey.split("_")[0];
            
            // 清理 Redis 中的推流信息
            String streamInfoKey = ROOM_STREAM_KEY + roomId;
            redisTemplate.delete(streamInfoKey);

            // 检查是否还有其他人在推流（多人连麦场景）
            Long remainingStreams = redisTemplate.opsForHash().size(streamInfoKey);
            
            // 如果没有其他推流，更新房间状态
            if (remainingStreams == null || remainingStreams == 0) {
                Room room = roomRepository.findByRoomId(roomId).orElse(null);
                if (room != null) {
                    room.setStatus(Room.RoomStatus.ENDED);
                    roomRepository.save(room);
                }
            }
        }

        Map<String, Object> response = new HashMap<>();
        response.put("code", 0);

        return ResponseEntity.ok(response);
    }

    /**
     * 处理录制完成回调
     * "史官"功能：关联游戏战报与语音录音，上传到OSS
     */
    @Transactional
    public ResponseEntity<Map<String, Object>> handleDvr(Map<String, Object> data) {
        String streamUrl = (String) data.get("stream_url");
        String filePath = (String) data.get("file");
        Long duration = data.get("duration") != null ?
                Long.parseLong(data.get("duration").toString()) : 0L;

        log.info("DVR callback - url: {}, file: {}, duration: {}", streamUrl, filePath, duration);

        if (streamUrl == null || filePath == null) {
            return ResponseEntity.ok(Map.of("code", 0, "message", "skip"));
        }

        // 从 stream_url 解析 roomId 和 sessionId
        // 格式: rtmp://server/app/roomId_sessionId
        String roomId = extractRoomIdFromUrl(streamUrl);
        String sessionId = extractSessionIdFromUrl(streamUrl);

        if (roomId == null) {
            log.warn("Could not extract roomId from stream url: {}", streamUrl);
            return ResponseEntity.ok(Map.of("code", 0, "message", "skip"));
        }

        // 本地录音文件路径
        File localFile = new File(localRecordingDir, filePath);
        String audioFileUrl;

        // 上传到本地存储
        if (storageService.isConfigured() && localFile.exists()) {
            try {
                StorageService.UploadResult uploadResult = storageService.uploadRecording(localFile, roomId, sessionId);
                audioFileUrl = uploadResult.getUrl();
                
                log.info("Recording uploaded to local storage: {} -> {}", filePath, audioFileUrl);

                // 如果上传成功，更新游戏场次的录音信息
                if (sessionId != null) {
                    gameSessionService.updateRecordingUrl(sessionId, audioFileUrl);
                }

                // 清理本地文件（可选）
                // localFile.delete();

            } catch (Exception e) {
                log.error("Failed to upload recording to local storage: {}", e.getMessage(), e);
                // 上传失败，使用本地路径
                audioFileUrl = constructAudioFileUrl(filePath);
            }
        } else {
            // 本地存储不可用（未配置或源文件不存在），退回构造的源文件路径
            audioFileUrl = constructAudioFileUrl(filePath);
            log.info("Local storage not available, using source path: {}", audioFileUrl);
        }

        // 存储到 Redis 中供后续关联
        String dvrKey = "dvr:" + roomId;
        redisTemplate.opsForValue().set(dvrKey, Map.of(
                "filePath", filePath,
                "audioUrl", audioFileUrl,
                "duration", duration,
                "completedAt", LocalDateTime.now().toString()
        ), 7, TimeUnit.DAYS);

        Map<String, Object> response = new HashMap<>();
        response.put("code", 0);
        response.put("message", "recorded");
        response.put("session_id", sessionId);
        response.put("audio_url", audioFileUrl);

        return ResponseEntity.ok(response);
    }

    /**
     * 验证 SRS 密钥
     */
    private boolean validateSrsSecret(Map<String, Object> data) {
        Object srsServer = data.get("srs_server");
        Object srsSecretParam = data.get("srs_secret");
        
        if (srsSecretParam != null && srsSecret.equals(srsSecretParam.toString())) {
            return true;
        }
        
        // 简化的验证：检查 action
        return "publish".equals(data.get("action")) || 
               "connect".equals(data.get("action"));
    }

    /**
     * 验证推流密钥
     */
    private boolean isValidStreamKey(String roomId, String streamKey) {
        // 从 Redis 获取房间的推流密钥
        String storedKey = (String) redisTemplate.opsForValue().get("stream_key:" + roomId);
        
        if (storedKey == null) {
            // 如果 Redis 中没有，生成一个新的（首次开播）
            String newKey = UUID.randomUUID().toString().replace("-", "").substring(0, 16);
            redisTemplate.opsForValue().set("stream_key:" + roomId, newKey, 30, TimeUnit.DAYS);
            return newKey.equals(streamKey);
        }
        
        return storedKey.equals(streamKey);
    }

    /**
     * 生成房间的推流密钥
     */
    public String generateStreamKey(String roomId) {
        String streamKey = UUID.randomUUID().toString().replace("-", "").substring(0, 16);
        redisTemplate.opsForValue().set("stream_key:" + roomId, streamKey, 30, TimeUnit.DAYS);
        return streamKey;
    }

    /**
     * 从 URL 提取房间ID
     */
    private String extractRoomIdFromUrl(String url) {
        if (url == null) return null;
        // rtmp://server/app/roomId_session -> roomId
        String[] parts = url.split("/");
        if (parts.length > 0) {
            String lastPart = parts[parts.length - 1];
            if (lastPart.contains("_")) {
                return lastPart.split("_")[0];
            }
            return lastPart;
        }
        return null;
    }

    /**
     * 从 URL 提取场次ID
     */
    private String extractSessionIdFromUrl(String url) {
        if (url == null) return null;
        String[] parts = url.split("/");
        if (parts.length > 0) {
            String lastPart = parts[parts.length - 1];
            if (lastPart.contains("_")) {
                String[] subParts = lastPart.split("_");
                return subParts.length > 1 ? subParts[1] : null;
            }
        }
        return null;
    }

    /**
     * 构造录音文件访问 URL
     */
    private String constructAudioFileUrl(String filePath) {
        // 根据实际文件存储位置构造 URL
        // 这里假设有 CDN 或文件服务
        return "/recordings/" + filePath;
    }

    /**
     * 拒绝推流
     */
    private ResponseEntity<Map<String, Object>> deny(String reason) {
        Map<String, Object> response = new HashMap<>();
        response.put("code", 1);
        response.put("reason", reason);
        return ResponseEntity.ok(response);
    }
}
