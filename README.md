# Game Voice Live — 游戏语音直播平台

> **圈即世界，直播即圈。圈是独立资源交互单位，一人一圈，圈圈隔离，桥接互通。**
> **圈内有层，层高可见累加，新人底层，层级越高眼界越广。**

---

## 目录

- [项目概述](#项目概述)
- [圈层核心哲学](#圈层核心哲学)
- [圈内圈层系统（V8）](#圈内圈层系统v8)
- [地区系统（地理身份）](#地区系统地理身份)
- [项目架构](#项目架构)
- [圈层系统详解](#圈层系统详解)
- [数据库模型](#数据库模型)
- [API 参考](#api-参考)
- [开发指南](#开发指南)
- [部署指南](#部署指南)

---

## 项目概述

Game Voice Live 是一个全栈游戏语音直播平台，采用 **Flutter + Spring Boot + SRS 流媒体服务器** 架构。

### 技术栈

| 层级 | 技术 | 版本 |
|------|------|------|
| 前端 | Flutter / Dart | SDK ^3.11.4 |
| 后端 | Spring Boot (Java 17) | 3.2.5 |
| 数据库 | MySQL + Redis | — |
| 流媒体 | SRS 5.0 (Simple-Rtmp-Server) | — |
| 推流 | RTMP / WHIP (WebRTC) | — |
| 分发 | HLS (m3u8) / HTTP-FLV | — |
| 构建 | Gradle (Kotlin DSL) / Maven | AGP 8.11.1 |

### 核心功能

- **语音直播** — WebRTC 连麦（最多 8 人），WHIP 推流
- **游戏直播** — RTMP/SRT 推流，摄像头采集，屏幕录制，画中画 (PiP)
- **圈层系统** — 一人一圈，三级可见性拦截，圈内直播聚合，流动性迁移
- **地区系统** — 注册即绑定地理身份，全国省市区三级联动选择，一人一地不可更改
- **公共论坛** — 跨圈的公共社交空间，按地区筛选内容
- **观众端** — HLS/FLV 播放
- **GM 管理** — 隐身跨圈巡查，权限控制，日志追溯

---

## 圈层核心哲学

### 什么是"圈"

圈(Circle)是一个**完全独立的社交-数据资源交互单位**。它不是简单的"群组"或"频道"，而是一个拥有完整的成员体系、直播房间生态、数据可见性规则和生命力周期的**微社会单元**。

### 核心约束：一人一圈

```
┌─────────────────────────────────────────────┐
│  用户 = 在唯一的一个圈中 │ 不在任何圈中       │
│  不能同时在两个圈                            │
│                                             │
│  原因：                                      │
│  ├─ 圈是完整的资源交互单位                    │
│  ├─ 用户100%精力注入一个圈 → 圈才有活力       │
│  ├─ 跨圈分裂 → 两个圈都涣散                   │
│  └─ 流动性需要锚点，不是分裂点                │
└─────────────────────────────────────────────┘
```

### 三级可见性拦截体系

圈对外的数据暴露分为三个级别，在后端 `RoomService` 中逐级拦截：

```
第一级 CIRCLE_ONLY（完全不可见）
  圈外用户 API 请求 → 返回空列表
  用户根本不知道存在这个房间

第二级 CIRCLE_MASK（遮罩可见）
  圈外用户可以看到房间存在
  但内容被替换为 "🔒 仅特定成员可访问"
  主播、人数、流地址均不可见

第三级 PUBLIC（公开）
  所有人可见，无限制
```

### 圈的流动性

圈不是静止的。圈的**生命力**由内部直播频率、成员互动密度决定：

```
高能量圈 ←──→ 低能量圈（遗迹）

流动性机制：
  ├─ 圈活跃度检测 → 直播频率、发言数、在线时长
  ├─ 用户迁移 → 从衰退圈流向活跃圈
  ├─ 游学模式 → 7天缓冲期，到期自主选择
  ├─ 数据桥接器 → 圈之间按规则交换资源
  └─ GM动态调参 → 门卫规则可配置、可修改
```

### 圈对用户不可见的设计原则

圈是**底层数据分组机制**，不是用户的社交标签：

```
用户看到：         底层实际：
  [公开]            → visibilityLevel = PUBLIC
  [密码]            → access = password
  [私密]            → access = circle → 自动绑定到用户所在的唯一圈
  
用户无感知 API 层：
  ├─ 不显示"圈"字
  ├─ 不显示"你在X圈"
  ├─ 房间右上角仅一个极简图标标识归属
  └─ 创建直播时自动绑定，无需用户选择

圈层感知 UI（V8）：
  ├─ 成员列表每个成员显示 Lv.N 徽章
  ├─ 看不到高等层级的成员（API 自动过滤）
  ├─ 编辑圈时可设置信息保密层级 currentInfoTier
  └─ GM/圈主看到全部层级（突破限制）
```

---

## 圈内圈层系统（V8）

### 核心概念：宝塔式累加可见

圈是封闭隔离的独立世界，但圈内并非一马平川——圈内有层，呈宝塔结构：

```text
         ▲
        ╱ ╲         层 N 能看见 1 + 2 + ... + N 层
       ╱   ╲         层 N 看不见 N+1 及以上
      ╱  15  ╲       ─────────────────────────
     ╱  ────  ╲      第15层 → 看得到 1~14
    ╱  ┌────┐  ╲     第5层  → 看得到 1~4
   ╱   │ 14 │   ╲    第1层  → 只看得到自己
  ╱    └────┘    ╲
 ╱   ┌──┐ ┌──┐   ╲
╱    │1 │~│13│    ╲
╱     └──┘ └──┘    ╲
────────────────────────
```

**核心规则：**
- **新人入圈 = 第 1 层**。圈创建时大家都是 1 层，信息对等
- **信息层级跃升**：随着圈的信息积累、成员升迁、保密需求提高，圈的 `currentInfoTier` 也在增长
- **累加可见**：层 5 的人能看到层 1+2+3+4+5 的人和内容，但看不到层 6 及以上
- **层 15 比层 5 看得多**，层 16 比层 15 又多一层——层级越高，视野越广
- **跨圈不可见**：即使你在圈 A 达到 20 层，圈 B 是另一个隔离的世界，与你无关

### 场景示例

```text
圈内信息层级 currentInfoTier = 11
成员分布：张三 Lv.1 | 李四 Lv.5 | 王五 Lv.10 | 圈主 Lv.99

王五的视角：→ 看到张三、李四、自己，及 1~10 层所有内容
张三的视角：→ 只看到自己，李四的内容都看不到，更别说王五的
圈主的视角：→ 看到全体（Lv.99 突破所有层限制）

另一个圈 B（信息层级 = 20）：完全隔离，A 圈无人可感知 B
```

### 权限对照

| 角色 | 圈层限制 | 可见范围 |
|------|---------|---------|
| 普通成员 Lv.1 | 受限 | 仅自己 |
| 普通成员 Lv.5 | 受限 | 层 1~5 |
| 管理员 Lv.50 | 受限 | 层 1~50 |
| 圈主 Lv.99 | 突破限制 | 所有层 |
| GM（房间隐形管理员） | **不受圈层限制** | 所有圈、所有层 |

### GM 与圈层

GM（Game Master）是**房间隐身的特殊管理员**，具备以下特权：

- **圈层免疫**：不受圈内层等级限制，可见全部成员和内容
- **隐身巡查**：对普通用户不可见
- **踢人/禁言**：可管理任何层级的成员
- **动态规则修改**：可修改圈的 `currentInfoTier` 和信息分级规则
- **跨圈巡查**：一个 GM 可以在多个房间活动

### 升迁与降级（预留）

升迁/降级的条件和触发逻辑尚未实现，预留给后续开发：

```java
// CircleService.java 预留扩展点
public void promoteMember(circleId, userId, delta)  // 升层
public void demoteMember(circleId, userId, delta)   // 降层
public void autoTierPromotion(circleId)              // 定时自动升层
```

可能的升迁条件（待定）：
- 活跃度达标（直播时长、发言数）
- 圈主/管理员手动提拔
- 系统根据贡献度自动升级
- GM 门卫规则动态生效

---

## 地区系统（地理身份）

### 一人一地，注册绑定

与圈的"一人一圈"同源设计：**地理身份**是用户的另一个不可分割属性。

```
圈 = 社交关系归属  → 一人一圈，不可同时在两个圈
地区 = 地理身份归属 → 一人一地，注册时绑定，后续不可更改
```

| 设计要素 | 实现 |
|---------|------|
| **注册必填** | 注册表单中"所在地区"为必填字段，与性别同级 |
| **三级联动选择** | 省/直辖市/港澳台 → 市 → 区/县/镇，侧滑面板 |
| **锁定不可改** | 注册后用户资料中的地区字段只读，无修改入口 |
| **身份证明** | 如需修改 → 出具身份证明 → GM后台操作 |
| **数据筛选** | 论坛帖子可按地区过滤 |

### 地区数据覆盖

```
全国34个省级行政区划全覆盖：
  ├── 4个直辖市（北京、天津、上海、重庆）
  ├── 5个自治区（内蒙古、广西、西藏、宁夏、新疆）
  ├── 23个省（河北至台湾）
  ├── 2个特别行政区（香港、澳门）
  └── 台湾地区

→ 主要城市和区县均有数据
→ 数据格式：RegionNode { name, children[] }
→ 层级：国家 → 省 → 市 → 区/县/镇
```

### 数据模型

```dart
class RegionNode {
  final String name;
  final List<RegionNode> children;
}

class RegionPath {
  final String country;   // 国家
  final String province;  // 省/直辖市
  final String city;      // 市
  final String district;  // 区/镇
}
```

```java
// User 实体中的地区字段
@Column private String regionCountry;
@Column private String regionProvince;
@Column private String regionCity;
@Column private String regionDistrict;
```

### UI 交互

```
注册表单 ──────────────────────────────
  所在地区 *
  ┌─────────────────────────────────────┐
  │ 📍 中国 · 广东省 · 深圳市 · 南山区  │
  │ 🔒 注册后不可更改，请填写常住或工作地 │
  └─────────────────────────────────────┘

论坛 ──────────────────────────────────
  AppBar: [📍] [🔍] [+]
          ↑ 点击弹出地区侧滑面板
            三级联动选择 → 帖子按地区过滤

地区侧滑面板 ──────────────────────────
  ┌─── 选择省份 ─── [确定] ─┐
  │ 📋 广东               → │
  │ 📋 北京               → │
  │ ...                     │
  └──────────────────────────┘
     → 选择城市 → 选择区/县
     → 每一步即时更新路径预览
```

### 一人一圈 + 一人一地的对照

```
               用户身份维度      约束        可更改性
────────────    ──────────      ────        ────────
社交归属         圈 (Circle)     一人一圈    可流动迁移
地理身份         地区 (Region)   一人一地    注册锁定
```

---

## 项目架构

```
┌──────────────────────────────────────────────────────────┐
│                    Flutter 前端 (lib/)                     │
│                                                           │
│  views/                                                   │
│  ├── auth/       登录/注册                                │
│  ├── home/       首页 + 创建直播页面                       │
│  ├── room/       语音房间 / 视频直播 / 投屏直播             │
│  ├── circle/     圈列表 / 圈详情 / 创建圈 / 编辑圈          │
│  ├── forum/      公共论坛                                 │
│  ├── viewer/     HLS/FLV 观众端                           │
│  ├── profile/    个人中心                                 │
│  ├── gm/         GM 管理面板                              │
│  └── splash/     开屏动画                                 │
│                                                           │
│  providers/   ←  Riverpod 状态管理层                      │
│  services/    ←  API 调用层                              │
│  models/      ← 数据模型层（含 region_model 地区数据）      │
│  widgets/     ← 通用组件层（含 region_picker 地区选择器）    │
│  config/      ← 服务器配置                                │
└──────────────────────┬───────────────────────────────────┘
                       │ HTTP / WebSocket
┌──────────────────────┴───────────────────────────────────┐
│                 Spring Boot 后端 (backend/)                 │
│                                                           │
│  controller/     REST API 端点                            │
│  ├── CircleController    /api/circles/*                   │
│  ├── RoomController      /api/rooms/*                     │
│  ├── SrsCallbackController  SRS 流回调                    │
│  ├── AuthController     认证                              │
│  └── ...其他控制器                                         │
│                                                           │
│  service/        业务逻辑层                                │
│  ├── CircleService               圈 CRUD + 一人一圈约束    │
│  ├── CircleTierVisibilityService 圈层累加可见性过滤（V8）    │
│  ├── CircleVisibilityService     三级拦截可见性判定         │
│  ├── CircleCacheService          圈 Redis 缓存一致性       │
│  ├── CircleMergeService          圈合并/拆分/解散          │
│  ├── CircleMigrationService      批量迁移/历史清理          │
│  ├── CircleRecommendationService 标签+社交+健康度推荐       │
│  ├── CircleHealthService         每日健康度评分            │
│  ├── RoomService                 房间管理 + 圈层可见性过滤   │
│  ├── RoomMemberService           成员管理 + 隐身GM处理     │
│  └── ...                                                  │
│                                                           │
│  entity/          JPA 实体                                │
│  repository/      JPA Repository                          │
│  security/        JWT 认证 + 权限                          │
│  circle/          圈上下文 (CircleContext)                 │
└──────────────────────┬───────────────────────────────────┘
                       │ on_publish / on_play / on_unpublish
┌──────────────────────┴───────────────────────────────────┐
│                SRS 5.0 流媒体服务器                         │
│                                                           │
│  推流: RTMP / WHIP → SRS → HLS / FLV                     │
│  回调解析: 记录推流/停流事件 → 关联圈ID                    │
│  拉流校验: 检查拉流用户的圈成员身份                        │
└──────────────────────────────────────────────────────────┘
```

### 数据流全景

```
用户 → 创建直播(选私密) 
  → POST /api/rooms { circleId, visibilityLevel: "CIRCLE_ONLY" }
  → RoomService.createRoom() 保存圈关联
  → SRS on_publish → 回调后端 → 记录推流事件
  
圈成员 → 查看圈内直播
  → GET /api/rooms/circle/{circleId}
  → RoomService.getCircleRooms() → 校验圈成员身份
  → 返回该圈 LIVE 房间列表

圈外人 → 查看同一端点
  → GET /api/rooms/circle/{circleId}
  → 非圈成员 → 返回空列表（第一级拦截）
  
用户迁移圈
  → PUT /api/circles/{circleId}/transfer
  → CircleService.addMember()
  → 自动 deactivateAllByUserId() → 退出旧圈
  → 一人一圈强制执行
```

---

## 圈层系统详解

### 圈数据模型

```java
// Circle 实体
Circle {
  circleId:          String   // 唯一标识 (CIR_xxx)
  name:              String   // 圈名称（不对用户显示）
  description:       String   // 圈描述
  circleType:        Enum     // PRIVATE / SEMI / PUBLIC
  inviteMode:        Enum     // INVITE_ONLY / APPLY / OPEN
  ownerId:           Long     // 圈主用户ID
  maxMembers:        Integer  // 成员上限
  isActive:          Boolean  // 是否活跃
  vitality:          Double   // 活跃度评分（后续）
  currentInfoTier:   Integer  // ⭐ 圈当前信息保密层级（V8）
}

// Room 实体中的圈字段
Room {
  circleId:          String?  // 所属圈ID (null=公开房间)
  visibilityLevel:   String   // CIRCLE_ONLY / CIRCLE_MASK / PUBLIC
  // Room 其他字段...
}

// CircleMember 成员关系
CircleMember {
  circleId:      String        // 所属圈
  userId:        Long          // 用户ID
  memberRole:    MemberRole    // OWNER / ADMIN / MEMBER
  isActive:      Boolean       // 是否活跃
  tier:          Integer       // ⭐ 圈层等级（V8）1=最低，新人默认
  expiresAt:     LocalDateTime // 游学到期时间（游学模式用）
  previousCircleId: String     // 来源圈（游学退回用）
}
```

### 一人一圈的强制链路

```
所有入圈操作 → addMember() → deactivateAllByUserId() → 建新成员记录
                                                        ↓
所有查圈操作 → findActiveCircleIdsByUserId() → 至多1条结果
                                                        ↓
所有绑圈操作 → onlyCircle?.id → 唯一圈ID
```

### 圈与直播的关系

```
一个圈 ─── 可以有 0..N 个直播间
一个直播间 ─── 属于 0..1 个圈（null = 公开）
一个用户 ─── 在 0..1 个圈中

直播间的可见性取决于圈身份：
  ┌─ 圈内成员 → 完整可见、可加入、可发言
  ├─ 圈外成员 → CIRCLE_ONLY: 完全不可见
  │              CIRCLE_MASK: 遮罩可见
  └─ GM/超管  → 全部可见（隐身穿越）
```

### 圈的生命周期

```
创建圈 → 活跃期（高频直播、密集交流）
  ↓
维持期（直播频率下降）
  ↓
衰退期 → 遗迹（几乎无直播、成员流失）
  ↓
迁移/合并 → 活跃圈吸收遗迹成员 → 数据桥接器喂资源
  ↓
复兴（接收新资源后重新活跃）
```

---

## 数据库模型

### 核心表关系

```
users ─── 1:N ─── circle_members ─── N:1 ─── circles
  │  (含 region_* 地区字段)                      │
  │                                            │
  └── 1:N ─── rooms ─── N:1 ──────────────────┘
                  │
                  └── 1:N ─── mic_seats
                  └── 1:N ─── room_members
                  └── 1:N ─── room_gms

circles ─── 1:N ─── circle_applications
         ─── N:N ─── (通过桥接器与其他圈)
```

### User 表地区字段

| 字段 | 类型 | 说明 |
|------|------|------|
| `region_country` | VARCHAR(64) | 国家（默认"中国"） |
| `region_province` | VARCHAR(64) | 省/直辖市/自治区 |
| `region_city` | VARCHAR(64) | 市 |
| `region_district` | VARCHAR(64) | 区/县/镇 |

### 关键约束

```sql
-- 一人一圈约束（应用层 + 数据库层）
-- CircleMember 表中，一个用户只能有一条 isActive=true 的记录
UNIQUE INDEX idx_user_active (user_id, is_active) WHERE is_active = true;
```

---

## API 参考

### 圈相关

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/circles` | 创建圈（一人一圈：自动退出旧圈） |
| GET | `/api/circles/mine` | 获取我的圈（至多1个） |
| GET | `/api/circles/discover` | 发现圈 |
| GET | `/api/circles/{circleId}` | 圈详情（含 userTier、currentInfoTier） |
| PUT | `/api/circles/{circleId}` | 更新圈（可设 currentInfoTier） |
| GET | `/api/circles/{circleId}/members` | 成员列表（按 tier 可见性过滤） |
| POST | `/api/circles/{circleId}/invite` | 邀请入圈（一人一圈：自动退出旧圈） |
| POST | `/api/circles/{circleId}/apply` | 申请入圈 |
| POST | `/api/circles/{circleId}/leave` | 退出圈 |
| POST | `/api/circles/{circleId}/transfer` | 转让圈主 |
| **V8 圈层** | | |
| GET | `/api/circles/{circleId}/my-tier` | 获取自己在圈中的层等级 |
| PUT | `/api/circles/{circleId}/members/{userId}/tier` | 设置成员圈层等级（圈主/管理员） |

### 房间相关

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/api/rooms` | 创建房间（支持 circleId + visibilityLevel） |
| GET | `/api/rooms` | 公开直播间列表（已过圈层过滤） |
| GET | `/api/rooms/circle/{circleId}` | 圈内直播间（圈外=空列表） |
| GET | `/api/rooms/{roomId}` | 房间详情 |
| POST | `/api/rooms/{roomId}/join` | 加入房间（含圈层校验） |
| GET | `/api/rooms/{roomId}/members` | 成员列表（隐身GM排除） |

### SRS 回调

| 路径 | 说明 |
|------|------|
| POST | `/api/srs/on_publish` | 推流开始 → 记录推流事件 |
| POST | `/api/srs/on_unpublish` | 推流结束 → 更新房间状态 |
| POST | `/api/srs/on_play` | 拉流开始 → 校验圈成员身份 |

---

## 开发指南

### 前置条件

- Flutter SDK ^3.11.4
- Java 17+
- Maven 3.8+
- MySQL 8.0+
- Redis 6.0+
- SRS 5.0（可选，推流需要）

### 启动后端

```bash
cd backend

# 1. 配置数据库
# 复制 .env.example 为 .env，填写 MySQL/Redis 配置
cp .env.example .env

# 2. 创建数据库
mysql -u root -p -e "CREATE DATABASE gamelive CHARACTER SET utf8mb4;"

# 3. 启动
mvn spring-boot:run -Dspring-boot.run.profiles=dev
```

### 启动前端

```bash
# 确保后端运行在 localhost:8080
# API 地址配置在 lib/config/server_config.dart

flutter run
```

### 构建 APK

```bash
flutter build apk --debug
# 输出: build/app/outputs/flutter-apk/app-debug.apk

flutter build apk --release
# 输出: build/app/outputs/flutter-apk/app-release.apk
```

---

## 部署指南

### Docker 部署

```bash
cd backend

# 使用 Docker Compose 启动全部服务
docker-compose up -d
# 包含: MySQL + Redis + Spring Boot + SRS
```

### 环境配置

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `SPRING_PROFILES_ACTIVE` | 环境 | `dev` |
| `MYSQL_HOST` | MySQL地址 | `localhost` |
| `REDIS_HOST` | Redis地址 | `localhost` |
| `SRS_API_URL` | SRS管理API | `http://localhost:1985` |
| `JWT_SECRET` | JWT签名密钥 | — |
| `OLIVE_GM_USERNAME` | 系统GM用户名 | `system_gm_olive` |

---

## 未来方向

### 圈桥接器（数据对接器）

```
圈A ─── 桥接器 ─── 圈B

桥接器 = 可配置的门卫规则
  ├─ 数据可用性声明（A有什么，B有什么）
  ├─ 按需取用（A需要香蕉 → 规则放行 → 拿到）
  ├─ GM 动态修改规则
  └─ 信用评分影响放行阈值
```

### 游学模式

```
用户迁移不是"直接换校"，而是"游学"：

T0:  用户 → 圈A（家园）
T1:  收到游学邀请 → 前往圈B
T2:  圈B游学（7天，VISITOR角色）
T3:  到期 → 选择留下 / 回家 / 继续游学
```

### 圈层自动升迁

- 基于活跃度的自动升层/降层判定
- 圈主/管理员手动提拔
- GM 门卫规则动态调整 tier
- 信息保密层级 `currentInfoTier` 随圈成长自动提升

### 数据追溯水印

- 图片嵌入不可见数字水印
- 泄露数据可溯源到具体用户
- 圈间桥接数据携带来源标识

### GM 后台管理系统

- 圈活跃度仪表盘
- 圈间桥接规则配置
- 用户迁移审计日志
- 跨圈数据流可视化
- 圈层等级管理面板

---

## 设计哲学摘要

```
圈不是社交标签    ─── 用户不应该知道自己在哪个圈
圈不是监狱        ─── 流动性机制让迁移自然且有温度
圈内有层          ─── 新人底层，层高累加可见，层级越高眼界越广
一人一圈          ─── 用户完整能量注入一个圈，圈才有生命力
一人一地          ─── 地理身份注册锁定，不可更改
三级拦截          ─── 从 API 到流地址的完整权限链路
圈层可见          ─── 层 N 看到 1~N，看不到 N+1 及以上
GM 突破圈层       ─── GM 不受层等级限制，可见全部
桥接器            ─── 圈之间按规则交换数据，不是无限制共享
GM 隐身巡查       ─── 特权账号可穿越所有圈，但对圈内用户不可见
数据追溯          ─── 所有出圈数据携带可溯源水印
游学              ─── 不是"直接换校"，是"游学7天再决定"
```

---

*Game Voice Live — 一个圈的诞生与消亡，是社交的呼吸。*
