# SRS 服务连接方法文档

## 概述

SRS (Simple Realtime Server) 是一个开源的流媒体服务器，用于处理 RTMP/WebRTC/HLS 等协议的流媒体传输。本文档详细说明如何在 Olive 项目中连接和使用 SRS 服务。

---

## 1. SRS 服务器配置

### 1.1 安装 SRS

```bash
# 克隆 SRS 仓库
git clone -b develop https://github.com/ossrs/srs.git
cd srs/trunk

# 编译
./configure && make

# 启动 SRS
./objs/srs -c conf/srs.conf
```

### 1.2 SRS 配置文件

创建 `conf/srs.conf` 或修改现有配置：

```conf
# SRS 主配置
listen              1935;
max_connections     1000;
srs_on_publish     http://localhost:8080/api/srs/publish;
srs_on_unpublish   http://localhost:8080/api/srs/unpublish;
srs_on_play        http://localhost:8080/api/srs/play;
srs_on_dvr         http://localhost:8080/api/srs/dvr;

# HLS 配置
hls {
    enabled         on;
    hls_path        ./objs/nginx/html/hls;
    hls_fragment    10;
    hls_window      60;
}

# HTTP API 配置
http_api {
    enabled         on;
    listen          1985;
}

# HTTP Server 配置
http_server {
    enabled         on;
    listen          8080;
    dir             ./objs/nginx/html;
}

# 推流认证
auth {
    publish {
        enabled     on;
        scheme      rtmp;
    }
}
```

### 1.3 环境变量配置

在 Olive Backend 中配置 SRS 相关环境变量：

```bash
# SRS 回调密钥（用于验证回调请求）
export SRS_SECRET=your-srs-secret-key

# SRS 服务器地址
export SRS_SERVER=rtmp://localhost:1935

# SRS HLS 访问地址
export SRS_HLS_URL=http://localhost:8080/hls
```

---

## 2. SRS 回调接口

Olive Backend 提供以下 SRS 回调接口：

### 2.1 推流鉴权回调

**接口**: `POST /api/srs/publish`

**触发时机**: 当客户端尝试推流时

**请求参数**:
```json
{
  "action": "on_publish",
  "app": "live",
  "stream": "room123",
  "client_id": "192.168.1.100:1935",
  "ip": "192.168.1.100",
  "vhost": "localhost",
  "param": "?token=xxx"
}
```

**响应**:
- 返回 HTTP 200: 允许推流
- 返回 HTTP 403: 拒绝推流

**业务逻辑**:
1. 验证 JWT Token
2. 检查用户是否为房间主播或嘉宾
3. 记录推流开始时间

### 2.2 停止推流回调

**接口**: `POST /api/srs/unpublish`

**触发时机**: 当客户端停止推流时

**请求参数**:
```json
{
  "action": "on_unpublish",
  "app": "live",
  "stream": "room123",
  "client_id": "192.168.1.100:1935"
}
```

**业务逻辑**:
1. 更新房间状态为"未开播"
2. 触发录制文件处理
3. 通知房间内用户"主播已下播"

### 2.3 播放鉴权回调

**接口**: `POST /api/srs/play`

**触发时机**: 当客户端尝试播放流时

**请求参数**:
```json
{
  "action": "on_play",
  "app": "live",
  "stream": "room123",
  "client_id": "192.168.1.101:1935",
  "ip": "192.168.1.101"
}
```

**响应**:
- 返回 HTTP 200: 允许播放
- 返回 HTTP 403: 拒绝播放

**业务逻辑**:
1. 检查房间是否存在
2. 检查用户是否被禁播
3. 记录观看日志

### 2.4 录制完成回调

**接口**: `POST /api/srs/dvr`

**触发时机**: 当 HLS 录制完成时

**请求参数**:
```json
{
  "action": "on_dvr",
  "app": "live",
  "stream": "room123",
  "cseq": "1",
  "path": "./objs/nginx/html/hls/room123.m3u8"
}
```

**业务逻辑**:
1. 将录制文件上传到阿里云 OSS
2. 关联录制文件到游戏场次
3. 生成回放链接

---

## 3. Flutter 客户端连接 SRS

### 3.1 推流地址生成

在 `lib/services/stream_url_service.dart` 中：

```dart
import 'package:dio/dio.dart';
import '../models/user_model.dart';

class StreamUrlService {
  static const String _baseRtmpUrl = 'rtmp://your-srs-server:1935/live';
  static const String _baseHlsUrl = 'http://your-srs-server:8080/hls';
  
  /// 生成推流地址
  /// 
  /// 参数:
  /// - roomId: 房间ID
  /// - userToken: JWT Token
  /// 
  /// 返回: RTMP 推流地址
  String generatePublishUrl(String roomId, String userToken) {
    return '$_baseRtmpUrl/$roomId?token=$userToken';
  }
  
  /// 生成播放地址 (HLS)
  /// 
  /// 参数:
  /// - roomId: 房间ID
  /// 
  /// 返回: HLS 播放地址
  String generatePlayUrl(String roomId) {
    return '$_baseHlsUrl/$roomId.m3u8';
  }
  
  /// 生成 WebRTC 播放地址
  /// 
  /// 参数:
  /// - roomId: 房间ID
  /// 
  /// 返回: WebRTC 播放地址
  String generateWebRTCUrl(String roomId) {
    return 'webrtc://your-srs-server/live/$roomId';
  }
}
```

### 3.2 使用 RTMP 推流

在 `lib/services/rtmp_stream_service.dart` 中：

```dart
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class RtmpStreamService {
  static const String _baseUrl = 'http://your-backend:8080/api';
  
  final Dio _dio;
  
  RtmpStreamService() : _dio = Dio();
  
  /// 开始推流
  /// 
  /// 参数:
  /// - roomId: 房间ID
  /// - userToken: JWT Token
  /// 
  /// 返回: 推流地址
  Future<String> startPublish(String roomId, String userToken) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/rooms/$roomId/start',
        options: Options(
          headers: {
            'Authorization': 'Bearer $userToken',
          },
        ),
      );
      
      if (response.statusCode == 200) {
        final streamUrl = response.data['data']['streamUrl'];
        return streamUrl;
      } else {
        throw Exception('Failed to start publishing');
      }
    } catch (e) {
      throw Exception('Error starting publish: $e');
    }
  }
  
  /// 停止推流
  Future<void> stopPublish(String roomId, String userToken) async {
    try {
      await _dio.post(
        '$_baseUrl/rooms/$roomId/stop',
        options: Options(
          headers: {
            'Authorization': 'Bearer $userToken',
          },
        ),
      );
    } catch (e) {
      throw Exception('Error stopping publish: $e');
    }
  }
}
```

### 3.3 使用 WebRTC 播放

在 `lib/services/webrtc_service.dart` 中：

```dart
import 'package:flutter_webrtc/flutter_webrtc.dart';

class WebRTCService {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  
  /// 创建 WebRTC 连接
  Future<void> createConnection(String roomId) async {
    final configuration = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {
          'urls': 'turn:your-turn-server:3478',
          'username': 'user',
          'credential': 'password',
        },
      ],
    };
    
    _peerConnection = await createPeerConnection(configuration);
    
    // 监听远程流
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
      }
    };
    
    // 创建 Offer
    final offer = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(offer);
    
    // 发送 Offer 到 SRS
    await _sendOfferToSRS(roomId, offer);
  }
  
  /// 发送 Offer 到 SRS
  Future<void> _sendOfferToSRS(String roomId, RTCSessionDescription offer) async {
    // 使用 WHIP 协议或自定义 API
    final whipUrl = 'http://your-srs-server:1985/rtc/v1/publish/$roomId';
    
    // 实现 WHIP/WHEP 协议交互
    // ...
  }
}
```

---

## 4. 后端服务连接 SRS

### 4.1 SRS HTTP API 调用

在 `backend/src/main/java/com/olive/service/SrsService.java` 中：

```java
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestTemplate;

@Service
public class SrsService {
    
    @Value("${srs.api.url:http://localhost:1985}")
    private String srsApiUrl;
    
    private final RestTemplate restTemplate;
    
    public SrsService(RestTemplate restTemplate) {
        this.restTemplate = restTemplate;
    }
    
    /**
     * 获取 SRS 服务器状态
     */
    public Map<String, Object> getServerStatus() {
        String url = srsApiUrl + "/api/v1/versions";
        return restTemplate.getForObject(url, Map.class);
    }
    
    /**
     * 获取当前推流列表
     */
    public List<Map<String, Object>> getStreams() {
        String url = srsApiUrl + "/api/v1/streams";
        Map<String, Object> response = restTemplate.getForObject(url, Map.class);
        return (List<Map<String, Object>>) response.get("streams");
    }
    
    /**
     * 踢出推流客户端
     */
    public void kickPublisher(String streamId) {
        String url = srsApiUrl + "/api/v1/streams/" + streamId;
        restTemplate.delete(url);
    }
}
```

### 4.2 SRS 回调控制器

在 `backend/src/main/java/com/olive/controller/SrsController.java` 中：

```java
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/srs")
public class SrsController {
    
    private final RoomService roomService;
    private final JwtTokenProvider tokenProvider;
    
    @PostMapping("/publish")
    public ResponseEntity<?> onPublish(@RequestBody Map<String, Object> params) {
        String stream = (String) params.get("stream");
        String token = extractToken(params);
        
        // 验证 Token
        if (!tokenProvider.validateToken(token)) {
            return ResponseEntity.status(403).body("Invalid token");
        }
        
        // 验证房间权限
        String roomId = extractRoomId(stream);
        if (!roomService.canPublish(roomId, token)) {
            return ResponseEntity.status(403).body("No permission");
        }
        
        return ResponseEntity.ok("Allowed");
    }
    
    @PostMapping("/unpublish")
    public ResponseEntity<?> onUnpublish(@RequestBody Map<String, Object> params) {
        String stream = (String) params.get("stream");
        String roomId = extractRoomId(stream);
        
        // 更新房间状态
        roomService.stopPublish(roomId);
        
        return ResponseEntity.ok("OK");
    }
    
    @PostMapping("/play")
    public ResponseEntity<?> onPlay(@RequestBody Map<String, Object> params) {
        String stream = (String) params.get("stream");
        String roomId = extractRoomId(stream);
        
        // 检查房间是否存在
        if (!roomService.roomExists(roomId)) {
            return ResponseEntity.status(404).body("Room not found");
        }
        
        return ResponseEntity.ok("Allowed");
    }
    
    @PostMapping("/dvr")
    public ResponseEntity<?> onDvr(@RequestBody Map<String, Object> params) {
        String stream = (String) params.get("stream");
        String path = (String) params.get("path");
        
        // 处理录制文件
        recordingService.processRecording(stream, path);
        
        return ResponseEntity.ok("OK");
    }
}
```

---

## 5. 测试 SRS 连接

### 5.1 使用 FFmpeg 推流测试

```bash
# 推流本地视频文件
ffmpeg -re -i test.mp4 -c copy -f flv rtmp://localhost:1935/live/room123

# 推流摄像头
ffmpeg -f avfoundation -i "0" -c:v libx264 -preset ultrafast \
  -c:a aac -f flv rtmp://localhost:1935/live/room123
```

### 5.2 使用 VLC 播放测试

```bash
# 播放 RTMP 流
vlc rtmp://localhost:1935/live/room123

# 播放 HLS 流
vlc http://localhost:8080/hls/room123.m3u8
```

### 5.3 使用 Flutter 客户端测试

```dart
// 在 Flutter 中测试推流
final streamService = RtmpStreamService();
final streamUrl = await streamService.startPublish('room123', userToken);

// 使用 video_player 播放
final controller = VideoPlayerController.network(streamUrl);
await controller.initialize();
controller.play();
```

---

## 6. 常见问题排查

### 6.1 推流失败

**问题**: 返回 HTTP 403 Forbidden

**原因**:
1. JWT Token 无效或过期
2. 用户没有推流权限
3. SRS 回调地址配置错误

**解决方法**:
```bash
# 检查 Token 是否有效
curl -H "Authorization: Bearer $TOKEN" http://localhost:8080/api/auth/validate

# 检查 SRS 回调配置
cat conf/srs.conf | grep srs_on_publish
```

### 6.2 播放卡顿

**问题**: HLS 播放卡顿严重

**原因**:
1. HLS 分片时间过长
2. 网络带宽不足
3. SRS 配置不合理

**解决方法**:
```conf
# 优化 HLS 配置
hls {
    hls_fragment    2;  # 减少到 2秒
    hls_window      10; # 减少到 10秒
}
```

### 6.3 WebRTC 连接失败

**问题**: WebRTC 无法建立连接

**原因**:
1. ICE 服务器配置错误
2. 防火墙阻止 WebRTC 端口
3. SRS WebRTC 配置未启用

**解决方法**:
```conf
# 启用 WebRTC
rtc_server {
    enabled on;
    listen 8000;
    protocol tcp;
}
```

---

## 7. 性能优化

### 7.1 SRS 性能调优

```conf
# 调整连接数
max_connections     5000;

# 启用多进程
pithy {
    enabled         on;
    pid             ./objs/srs.pid;
}

# 调整 HLS 缓存
hls {
    hls_bandwidth   500000;  # 500 Kbps
    hls_storage     on;
    hls_storage_dir ./objs/nginx/html/hls;
}
```

### 7.2 后端服务优化

```yaml
# application.yml
spring:
  thred-pool:
    core-size: 10
    max-size: 50
    queue-capacity: 100

# Redis 缓存优化
redis:
  timeout: 5000
  lettuce:
    pool:
      max-active: 20
      max-idle: 10
```

---

## 8. 安全建议

1. **启用推流鉴权**: 始终使用 JWT Token 验证推流权限
2. **限制推流带宽**: 防止单个用户占用过多带宽
3. **启用 HTTPS**: 生产环境必须使用 HTTPS
4. **定期更新 SRS**: 及时修复安全漏洞
5. **监控异常流量**: 使用 Prometheus + Grafana 监控

---

## 9. 参考资料

- [SRS 官方文档](https://github.com/ossrs/srs/wiki)
- [RTMP 协议规范](https://www.adobe.com/devnet/rtmp.html)
- [WebRTC API 文档](https://webrtc.googlesource.com/src/)
- [Olive 项目文档](http://docs.olive-live.com)

---

**文档版本**: v1.0  
**更新日期**: 2026-05-08  
**维护者**: Olive 开发团队
