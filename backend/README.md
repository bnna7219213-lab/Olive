# Olive-混元推流 后台系统

> 游戏语音直播房间后台系统 | Spring Boot 3.2 + MySQL + Redis

---

## 项目简介

**Olive Backend** 是 Olive-混元推流项目的核心业务后台，采用 Spring Boot 3.2 构建，为 Flutter 客户端与 SRS 流媒体服务器提供完整的业务支撑。

### 架构定位

```
┌─────────────────────────────────────────────────────────┐
│                    客户端层 (Flutter)                     │
│              Android / iOS / Web / Windows               │
└───────────────────────────┬─────────────────────────────┘
                            │
                            ▼ HTTP/WebSocket
┌─────────────────────────────────────────────────────────┐
│                   Olive Backend (本项目)                  │
│                                                          │
│   ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐   │
│   │ 用户管理 │  │ 房间管理 │  │ 礼物系统 │  │ 支付系统 │   │
│   └─────────┘  └─────────┘  └─────────┘  └─────────┘   │
│                                                          │
│   "大脑层" - 业务逻辑、安全鉴权、数据持久化                │
└───────────────────────────┬─────────────────────────────┘
                            │
                            ▼ HTTP Callback
┌─────────────────────────────────────────────────────────┐
│                   SRS 流媒体服务器                        │
│                                                          │
│   "工具层" - 媒体流传输 (RTMP/HLS/WHIP)                  │
└─────────────────────────────────────────────────────────┘
```

---

## 核心功能模块

### 1. 门卫功能 - 安全推流鉴权

| 功能 | 说明 |
|------|------|
| **SRS HTTP Callback** | 推流/停止推流时回调后台验证 |
| **JWT Token 校验** | 验证用户身份合法性 |
| **房间权限验证** | 验证用户是否为房间主播/嘉宾 |
| **防盗播机制** | 防止未授权推流占用资源 |

### 2. 管家功能 - 麦位管理

| 功能 | 说明 |
|------|------|
| **8个麦位状态** | 实时维护麦位使用情况 |
| **申请/离开** | 用户申请上麦，主播审核 |
| **静音控制** | 静音/解除静音麦位 |
| **锁定麦位** | 锁定麦位禁止他人申请 |
| **WebSocket通知** | 实时推送麦位变化 |

### 3. 史官功能 - 游戏数据关联

| 功能 | 说明 |
|------|------|
| **游戏战报** | 记录游戏得分、击杀等数据 |
| **录音关联** | 关联 SRS 录制的音频文件 |
| **历史战绩** | 支持回放查看历史表现 |
| **OSS上传** | 录音自动上传阿里云OSS |

### 4. 收银员功能 - 虚拟经济

| 功能 | 说明 |
|------|------|
| **礼物赠送** | 观众向主播赠送礼物 |
| **金币扣减** | 原子性扣减用户余额 |
| **收益统计** | 主播收益实时计算 |
| **流水记录** | 完整交易流水可追溯 |
| **特效通知** | WebSocket 推送礼物特效 |

### 5. 支付服务

| 功能 | 说明 |
|------|------|
| **支付宝支付** | APP支付/网页支付 |
| **微信支付** | APP支付 |
| **充值套餐** | 5档套餐可选 |
| **异步回调** | 支付结果异步通知 |
| **幂等处理** | 防止重复扣款 |

### 6. 短信服务

| 功能 | 说明 |
|------|------|
| **阿里云短信** | 登录验证码 |
| **频率限制** | 每小时5次/每天10次 |
| **黑名单机制** | 失败5次自动拉黑 |

### 7. 云存储服务

| 功能 | 说明 |
|------|------|
| **阿里云OSS** | 录音/图片存储 |
| **签名URL** | 私有文件安全访问 |
| **CDN分发** | 全球节点加速 |
| **自动清理** | 过期文件自动删除 |

---

## SRS Solo 与 依赖后台服务的对比

### 技术架构对比

| 对比维度 | 纯 SRS Solo | SRS + Olive后台 |
|---------|:-----------:|:---------------:|
| **推流鉴权** | ❌ 无 | ✅ JWT + 数据库 |
| **房间管理** | ❌ 无 | ✅ 8麦位+状态 |
| **用户体系** | ❌ 无 | ✅ 完整注册登录 |
| **麦位管理** | ❌ 无 | ✅ 申请/静音/锁定 |
| **礼物系统** | ❌ 无 | ✅ 赠送/特效/分成 |
| **支付功能** | ❌ 无 | ✅ 支付宝/微信 |
| **数据存储** | ❌ 无 | ✅ MySQL |
| **实时通知** | ❌ 无 | ✅ WebSocket |
| **录制管理** | ⚠️ 简单 | ✅ 自动上传OSS |
| **业务扩展** | ❌ 受限 | ✅ 微服务架构 |

### 为什么选择 SRS + 后台架构？

**1. 安全性考量**
- 纯 SRS 无法防止非法推流
- 任何人都可能占用服务器资源
- Olive后台提供完整的JWT鉴权机制

**2. 业务完整性**
- 纯 SRS 只能做简单的直播推流
- 无法实现游戏社交的核心玩法（麦位、礼物、连麦）
- 无法进行商业变现

**3. 数据驱动**
- 纯 SRS 无数据存储能力
- 无法分析用户行为
- 无法进行精细化运营

**4. 商业变现**
- 虚拟货币系统需要后台支持
- 支付接口需要商户资质
- 主播收益需要复杂的计算逻辑

### 适用场景选择

| 场景 | 推荐方案 | 原因 |
|------|---------|------|
| 个人快速开播 | 纯 SRS | 5分钟搭建，无需配置 |
| 游戏语音社交 | **SRS + Olive** | 麦位/礼物/支付完整支持 |
| 在线教育 | SRS + 简单后台 | 课程关联、用户管理 |
| 电商直播 | SRS + 电商后台 | 商品、订单、客服系统 |

---

## 技术栈

| 技术 | 版本 | 用途 |
|------|------|------|
| Java | 17+ | 编程语言 |
| Spring Boot | 3.2 | 基础框架 |
| Spring Security | 6.x | 安全认证 |
| JWT | - | Token认证 |
| Spring Data JPA | 3.x | ORM框架 |
| MySQL | 8.0 | 主数据库 |
| Redis | 6.0 | 缓存/会话 |
| Spring WebSocket | - | 实时通信 |
| 阿里云 OSS SDK | - | 云存储 |
| Alipay SDK | - | 支付宝 |
| Wechat Pay SDK | - | 微信支付 |
| 阿里云 SMS SDK | - | 短信服务 |

---

## 快速开始

### 环境要求

| 软件 | 版本要求 |
|------|---------|
| JDK | 17+ |
| MySQL | 8.0+ |
| Redis | 6.0+ |
| Maven | 3.8+ |
| SRS | 5.0+ |

### 1. 配置数据库

```sql
CREATE DATABASE olive DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

### 2. 修改配置文件

```yaml
# application.yml
spring:
  datasource:
    url: jdbc:mysql://localhost:3306/olive
    username: root
    password: your_password
  
  data:
    redis:
      host: localhost
      port: 6379
```

### 3. 配置环境变量

```bash
export DB_PASSWORD=your_password
export REDIS_PASSWORD=
export JWT_SECRET=your-256-bit-secret
export SRS_SECRET=your-srs-secret

# 阿里云OSS (可选)
export OSS_ENDPOINT=oss-cn-hangzhou.aliyuncs.com
export OSS_BUCKET=olive-live
export OSS_ACCESS_KEY_ID=your-key
export OSS_ACCESS_KEY_SECRET=your-secret

# 支付宝 (可选)
export ALIPAY_APP_ID=your-app-id
export ALIPAY_PRIVATE_KEY=your-private-key

# 微信支付 (可选)
export WECHAT_APP_ID=your-app-id
export WECHAT_MCH_ID=your-mch-id
```

### 4. 编译运行

```bash
# 编译打包
mvn clean package -DskipTests

# 运行
java -jar target/olive-backend-1.0.0.jar

# 或使用 Maven 运行
mvn spring-boot:run
```

### 5. Docker 部署 (推荐)

```bash
# 一键启动
docker-compose up -d

# 查看日志
docker-compose logs -f backend
```

---

## API 接口文档

### 认证接口

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/auth/register` | 用户注册 |
| POST | `/api/auth/login` | 用户登录 |
| POST | `/api/auth/refresh` | 刷新Token |
| POST | `/api/auth/sms/send` | 发送验证码 |
| POST | `/api/auth/sms/verify` | 验证验证码 |

### 房间接口

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/rooms` | 获取直播间列表 |
| GET | `/api/rooms/{id}` | 获取房间详情 |
| POST | `/api/rooms` | 创建房间 |
| POST | `/api/rooms/{id}/start` | 开播 |
| POST | `/api/rooms/{id}/stop` | 结束直播 |
| POST | `/api/rooms/{id}/mic-apply` | 申请上麦 |
| POST | `/api/rooms/{id}/mic-leave` | 下麦 |
| POST | `/api/rooms/{id}/mic/mute` | 静音麦位 |

### SRS 回调接口

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/srs/publish` | 推流鉴权 |
| POST | `/api/srs/unpublish` | 停止推流 |
| POST | `/api/srs/play` | 播放鉴权 |
| POST | `/api/srs/dvr` | 录制完成 |

### 游戏接口

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/games/sessions` | 创建游戏场次 |
| POST | `/api/games/sessions/{id}/start` | 开始游戏 |
| POST | `/api/games/sessions/{id}/end` | 结束游戏 |
| GET | `/api/games/sessions/{id}/replay` | 获取战报回放 |

### 礼物接口

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/gifts` | 获取礼物列表 |
| POST | `/api/gifts/send` | 发送礼物 |

### 支付接口

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/packages` | 获取充值套餐 |
| POST | `/api/pay/alipay` | 支付宝支付 |
| POST | `/api/pay/wechat` | 微信支付 |
| POST | `/api/pay/alipay/callback` | 支付宝回调 |
| POST | `/api/pay/wechat/callback` | 微信回调 |

---

## WebSocket 接口

### 连接地址

```
ws://localhost:8080/ws
```

### 订阅主题

| 主题 | 说明 |
|------|------|
| `/topic/room/{roomId}/events` | 房间事件 |
| `/topic/room/{roomId}/mic` | 麦位变化 |
| `/topic/room/{roomId}/gifts` | 礼物特效 |
| `/topic/room/{roomId}/game` | 游戏事件 |
| `/user/{userId}/queue/messages` | 私信 |

---

## SRS 配置

### SRS 配置文件

```json
{
    "listen": 1935,
    "srs_on_publish": "http://backend:8080/api/srs/publish",
    "srs_on_unpublish": "http://backend:8080/api/srs/unpublish",
    "srs_on_dvr": "http://backend:8080/api/srs/dvr",
    "hls": {
        "enabled": true,
        "hls_path": "./objs/nginx/html/hls"
    }
}
```

---

## 后台进程管理

### Systemd 方式

```bash
# 创建服务文件
sudo cat > /etc/systemd/system/olive-backend.service << EOF
[Unit]
Description=Olive Backend Service
After=network.target mysql.service redis.service

[Service]
Type=simple
User=olive
ExecStart=/usr/bin/java -jar /opt/olive/app/olive-backend.jar
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# 启动服务
sudo systemctl start olive-backend
sudo systemctl enable olive-backend
```

### Docker 方式

```bash
# 后台运行
docker run -d \
  --name olive-backend \
  -p 8080:8080 \
  -e SPRING_PROFILES_ACTIVE=prod \
  -e DB_PASSWORD=xxx \
  olive-backend:latest
```

---

## 项目结构

```
backend/
├── src/main/java/com/olive/
│   ├── OliveApplication.java     # 启动类
│   ├── config/                  # 配置类
│   │   ├── SecurityConfig.java
│   │   ├── WebSocketConfig.java
│   │   ├── CorsConfig.java
│   │   └── RedisConfig.java
│   ├── controller/              # 控制器
│   │   ├── AuthController.java
│   │   ├── RoomController.java
│   │   ├── SrsController.java
│   │   ├── GiftController.java
│   │   ├── PaymentController.java
│   │   ├── SmsController.java
│   │   └── FileController.java
│   ├── service/                 # 业务逻辑
│   │   ├── UserService.java
│   │   ├── RoomService.java
│   │   ├── GiftService.java
│   │   ├── PaymentService.java
│   │   ├── SmsService.java
│   │   └── OssService.java
│   ├── entity/                  # 实体类
│   │   ├── User.java
│   │   ├── Room.java
│   │   ├── MicSeat.java
│   │   ├── Gift.java
│   │   ├── RechargeOrder.java
│   │   └── RechargePackage.java
│   ├── repository/              # 数据访问
│   ├── dto/                     # 数据传输对象
│   ├── security/                # 安全认证
│   │   ├── JwtTokenProvider.java
│   │   ├── JwtAuthFilter.java
│   │   └── UserDetailsServiceImpl.java
│   ├── websocket/               # WebSocket
│   │   ├── WebSocketHandler.java
│   │   └── WebSocketConfig.java
│   └── exception/                # 异常处理
│       ├── GlobalExceptionHandler.java
│       └── BusinessException.java
└── src/main/resources/
    ├── application.yml
    └── application-prod.yml
```

---

## 部署方案

详细的部署方案请参考: [DEPLOYMENT_GUIDE.md](../DEPLOYMENT_GUIDE.md)

### 部署检查清单

- [ ] 服务器资源满足要求
- [ ] 数据库已创建
- [ ] Redis 已配置
- [ ] 环境变量已设置
- [ ] 防火墙已开放端口
- [ ] SSL证书已配置
- [ ] Nginx 反向代理已配置
- [ ] SRS 已配置回调地址
- [ ] 云服务已开通（OSS/支付/短信）

---

## 性能优化

### JVM 参数建议

```bash
JAVA_OPTS="-Xmx4g -Xms1g -XX:+UseG1GC -XX:MaxGCPauseMillis=200"
```

### 数据库连接池

```yaml
spring:
  datasource:
    hikari:
      maximum-pool-size: 20
      minimum-idle: 5
      connection-timeout: 30000
```

### Redis 配置

```bash
maxmemory 2gb
maxmemory-policy allkeys-lru
```

---

## 监控与日志

### 日志配置

```yaml
logging:
  level:
    com.olive: DEBUG
    org.springframework: INFO
  file:
    name: logs/olive-backend.log
```

### 健康检查

```bash
# API 健康检查
curl http://localhost:8080/api/health

# SRS 状态检查
curl http://localhost:8080/api/srs/status
```

---

## 常见问题

| 问题 | 解决方案 |
|------|---------|
| 推流失败 | 检查JWT Token是否有效，检查SRS回调地址 |
| WebSocket断开 | 检查Nginx WebSocket配置，增加超时时间 |
| 支付回调失败 | 检查回调地址是否可公网访问，检查防火墙 |
| 录音上传失败 | 检查OSS配置，检查网络连通性 |

---

## 技术支持

| 渠道 | 联系方式 |
|------|---------|
| 文档 | docs.olive-live.com |
| 邮箱 | support@olive-live.com |
| 官网 | www.olive-live.com |

---

## License

MIT License

---

**文档版本**: v1.0  
**更新日期**: 2026-04-28  
**项目名称**: Olive-混元推流  
**后端版本**: Olive Backend v1.0.0
