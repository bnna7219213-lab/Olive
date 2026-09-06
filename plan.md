# Olive (Game Voice Live) 项目分析与下一步计划

> 生成: 2026-09-06 | 修订: 2026-09-06 (v2, H1 范围扩展) | 修订: 2026-09-06 (v3, 决策落地 + P0 开工)
> 审计报告: `docs/A1-circle-v5-v8-audit.md`

---

## 〇、当前状态（v3）

**已决策（本次拍板）**
- ✅ `currentInfoTier` → **补真实语义**，不删除。P2-11 从"二选一"变为"必须实现"
- ✅ 接受 `ddl-auto: none` → 迁移脚本成为唯一真相来源，P1-6 强制执行
- 🔲 待决：升迁阈值参数 / 游学 VISITOR 是否占名额 / `/admin/**` permitAll 是否有意

**进行中**
- ▶ P0-1 三级拦截接线（本阶段唯一重点）

**执行纪律**
- 遵循用户惯例：先审计 → 跨版本修齐 → 再升级。P0 未验收前不进入 P1/P2
- H1 修好前，任何功能迭代都是给漏水的容器加水

---

## 一、项目现状

### 技术栈
- 前端: Flutter ^3.11.4, Riverpod + Provider, flutter_webrtc, dio, hive
- 后端: Spring Boot 3.2.5 (Java 17), JPA + MySQL + Redis, JWT
- 流媒体: SRS 5.0 (RTMP/WHIP 推, HLS/FLV 拉), 回调有 secret 校验
- 构建: Gradle Kotlin DSL (AGP 8.11.1) + Maven

### 模块完成度（经审计校正）
| 模块 | 名义 | 实际 |
|------|------|------|
| 认证/用户 | ✅ | ✅ |
| 圈 CRUD / 成员管理 | ✅ | ✅（有 M4/M11 缺陷） |
| **三级可见性拦截** | ✅ | ❌ **三套并行逻辑，全部残缺**（见下） |
| V8 圈层 tier | ✅ | ⚠️ 仅对"成员列表"生效 |
| **`currentInfoTier`** | ✅ | ❌ 可写零读取 → 已决策补语义 |
| **数据库迁移 V1-V8** | ✅ | ❌ Flyway 未引入 → 已决策 ddl-auto:none |
| 地区系统 | ✅ | ✅ |
| 直播推拉流 | ✅ | ✅ |
| 房间管理 | ✅ | ❌ join/详情/seats 无圈校验 |
| 论坛 | ✅ | ❌ 有 circleId/visibility 字段但不过滤 |
| GM / 经济 / admin | ✅ | ⚠️ admin 路径 permitAll 待查 |
| `expiresAt`/`previousCircleId` | README 称 V8 已建 | ❌ 字段不存在，需从零新建 |

---

## 二、审计结论

### H1 范围扩展（v2 补充，比初版严重）

"三级拦截未接线"**不是房间一处的问题，是三套并行可见性逻辑全部残缺**：

| 逻辑 | 位置 | 状态 |
|------|------|------|
| 第一套 | `CircleService.canViewCircleFull / isInvisible / isMasked` | 方法完整，零调用 |
| 第二套 | `CircleVisibilityService` | `getRoomCircle`/`getPostCircle` 硬返回 null，`getRoomVisibilityLevel`/`getPostVisibility` 硬编码 "CIRCLE_ONLY" |
| 第三套 | `RoomService.applyCircleFilter / applyCircleFilterSingle / checkJoinCircle / maskRoom` | 方法完整，零调用 |

受影响的三个入口：
1. **房间**：`GET /api/rooms`、`/{roomId}`、`/seats`、`/join`、`/mic-apply` 全不过滤
2. **论坛**：`ForumPost` 实体有 `circleId`(:75) / `visibility`(:82) 字段，但
   `getPosts`/`getEssencePosts`/`searchPosts`/`getPost` 全部只按 category/status 过滤
   → CIRCLE_ONLY 帖子公开可读
3. **分享**：`ShareController` 调 `CircleVisibilityService` 的 stub，
   `getContentCircle()` 永远返回 null → 永远走"公开放行"分支
   → 圈外访问 `/api/share/room/{id}` 对任何 CIRCLE_ONLY 内容拿到 `accessible:true`

**结论**：这不是"漏接线"，是同一功能写了三遍、没有一遍完成。

### 迁移脚本新增问题（V7）
- 同样大量使用 MariaDB 专有语法 `ADD COLUMN IF NOT EXISTS`
- **重复加列**：`respond_time`/`expire_time`/`reversible`/`rollback_deadline` 在 V5 已建，V7 又 ALTER
- **表名漂移**：V7 `ALTER TABLE comments` 指向 `comments`，但实体 `PostComment` 映射的表名是 `post_comments`
  → 即使启用 Flyway 也会改错表

### 完整清单
高危 6 项（H1-H6）、中危 12 项（M1-M12）、低危 6 项（L1-L6），见审计报告。

---

## 三、执行计划

### P0 — 安全止血（进行中）

**P0-1 接线三级拦截** ◀ 当前
1. 统一为**单一可见性判定入口**，废弃三套重复逻辑中的两套（保留 `RoomService` 那套，
   因为最完整；`CircleVisibilityService` 的 stub 方法改由真实 Repository 支撑，供 ShareController 用）
2. `RoomController.getLiveRooms` → 全量拉 LIVE 房间 + `applyCircleFilter` + 内存分页
   （先分页后过滤会导致 totalElements 错乱，必须反序）
3. `RoomController.getRoom` → `applyCircleFilterSingle`，null 转 404
4. `RoomController.getRoomSeats` / `applyForMic` → 复用同一拦截
5. `RoomMemberService.joinRoom` → 接入 `checkJoinCircle` + tier 校验
6. `ForumService` 四个查询接入同一过滤器
7. 修 `maskRoom`：不透出 `circleId`/`visibilityLevel`（遮罩的目的是只感知房间存在，
   泄漏圈内部标识等于把可见性策略也暴露）
8. 修 `CircleVisibilityService` 四个 stub → 接 `RoomRepository`/`ForumPostRepository`

**P0-2 收紧 SecurityConfig**
- `GET /api/rooms/**` 改为需认证（否则 CircleInterceptor 拿不到用户，CircleContext 恒空）
- 仅保留 `/api/auth/**`、`/api/srs/**` permitAll
- 核查 `/admin/**` permitAll 是否导致匿名后台

**P0-3 修缓存一致性**
- `addMember` 退旧圈时逐个 `removeFromCircleCache`
- `setMemberTier` 后失效 tier 缓存
- `CircleContext` 增补 userId 的 tier 快照

**P0-4 其他**
- `@Modifying` 4 处补 `clearAutomatically = true`
- SRS secret 去默认值（生产缺配直接启动失败，不 fallback）

**P0 验收标准**
- 匿名访问 `GET /api/rooms` → 401
- 圈外用户请求 `GET /api/rooms` 与 `/{roomId}` → 不出现 CIRCLE_ONLY 房间
- 圈外访问 `GET /api/share/room/{id}` → 不再 `accessible:true`
- 退圈后立即失去旧圈可见性（<1 秒）

---

### P1 — 数据一致性与基建
6. 引入 Flyway + `ddl-auto: none`（已决策），改造 V1-V8 为 MySQL 8.0 合法语法
   - 删除 MariaDB 专有语法、删除 V7 重复加列、修正 `comments` → `post_comments`
   - "一人一圈"用 `users.active_circle_id` 唯一索引替代非法的部分唯一索引
   - 或 `@Lock(PESSIMISTIC_WRITE)` 保护 `addMember`
7. 迁移与实体对齐（补 `idx_circle_members_tier`，逐列核对）
8. 补测试骨架

### P2 — 圈层体系真正落地（原 Phase B，依赖 P0）
9. `promoteMember / demoteMember / autoTierPromotion`
10. Flyway V9：`tier_change_log` 审计表 + GMLogService 联动
11. **实现 `currentInfoTier` 真实语义（已决策：实现，不删除）**
    - 语义定义：圈的"信息天花板"，成员 tier > currentInfoTier 时其内容对该圈隐藏
      （即 currentInfoTier 是圈主可调控的信息发布上限，而非自动成长值）
    - 接入点：成员列表、房间列表、论坛帖子三处过滤统一读取
    - 编辑圈 UI 保留，补上下限校验与影响提示
12. `transferOwnership` 同步调整双方 tier（新圈主 tier=99）
13. `isGMInCircle` 真正查 `RoomGM`
14. `addMember` 复用软删除行时重置 tier=1
15. 统一 `isHiddenByTier` 与 `filterVisibleMembers` 的 bypass 规则
16. `buildMemberResponses` 批量查用户，消除 N+1
17. `Circle.tags` 用 Jackson 序列化

### P3 — 游学模式（前提已修正：字段需从零新建）
18. V10 迁移加 `circle_members.expires_at` / `previous_circle_id` / `member_status(VISITOR)`
19. `POST /api/circles/{id}/visit` 游学申请（7 天，VISITOR）
20. 到期任务：留下 / 回家 / 续游学
21. 前端：游学状态卡片 + 倒计时 + 到期选择弹窗

### P4 — 圈桥接器
22. `circle_bridge` 表 + 门卫规则引擎 + 来源标识

### P5 — 工程化收尾
23. `applicationId com.example.demo` → 正式包名，清理 `demo.iml`
24. 补 `docker-compose.yml` + `.env.example`
25. 合并 Vitality/Health/FlowEffect 三个重叠服务
26. 数据追溯水印
27. `circle_recommendations` 表存废判定

---

## 四、待你拍板（剩余）

1. **升迁阈值参数** — 活跃度阈值、结算周期、是否允许自动降级
2. **游学 VISITOR 是否占用"一人一圈"名额** — 建议不占用
3. **`/admin/**` permitAll 是否有意** — 决定 P0-2 改动范围

## 五、未审计盲区（诚实交底，不影响 P0）

1. `V6__add_interaction_tables.sql` 未读
2. `CircleMergeService` / `CircleMigrationService` 未读
3. `CircleCacheService` 未读（疑似第二套重复 Redis 逻辑）
4. `CircleVitalityService` / `CircleHealthService` / `CircleFlowEffectService` 未读
5. `GMController` / `AdminController` 未读（匿名后台疑点无结论）
6. `SrsCallbackService` on_play 是否校验圈成员身份，无确凿结论
7. `data.sql` 与迁移脚本冲突未验证
8. **前端（Flutter）未审计** — 尤其是否依赖匿名 `GET /api/rooms`，
   这直接决定 P0-2 收紧 SecurityConfig 时前端要不要同步改

## 六、风险

- P0 会改变匿名可访问的公开行为，若前端已依赖匿名 `GET /api/rooms`，需同步改前端
- 引入 Flyway + `ddl-auto: none` 后现有开发库结构可能对不上，需重建测试库验证
- 三个圈健康度服务职责重叠，P4 前建议先合并
- 三套可见性逻辑合并时，`CircleVisibilityService` 被 `ShareController` 依赖，
  删之前必须先改 stub 为真实实现，否则分享功能直接 NPE
