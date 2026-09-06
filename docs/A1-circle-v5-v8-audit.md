# Phase A.1 审计报告：圈系统 V5–V8 跨版本一致性审计

> 审计日期: 2026-09-06
> 审计范围: backend/src/main/java/com/gamelive + backend/src/main/resources/db/migration
> 方法: 静态代码审计（无运行时验证），逐文件通读 + 调用链追踪
> 只读审计，未修改任何代码

---

## 摘要

审计发现 **6 个高危问题**。最严重的结论是：

> **README 描述的"三级可见性拦截体系"实际上根本没有接到任何端点上。**
> 过滤方法全部存在但零调用，所有房间 GET 接口允许匿名访问，圈外用户可以看到 CIRCLE_ONLY 房间的全部内容。

同时发现 Flyway 从未启用，V1–V8 迁移脚本是死文件；V8 的核心概念 `currentInfoTier` 可写但完全无效。

---

## 一、高危问题（HIGH）

### H1. 三级拦截体系完全未接线 —— 圈外用户可看到 CIRCLE_ONLY 房间
**严重级别: 高（安全/数据泄露）**

`RoomService` 中实现了完整的一套过滤方法，但**没有任何调用方**：

| 方法 | 定义位置 | 调用次数 |
|------|---------|---------|
| `applyCircleFilter(List)` | RoomService:286 | 0 |
| `applyCircleFilterSingle` | RoomService:325 | 0 |
| `checkJoinCircle` | RoomService:346 | 0 |
| `maskRoom` | RoomService:357 | 0（仅被上述死方法调用） |

`RoomController` 的实际端点全部绕过过滤：

| 端点 | 实际行为 | 应有行为 |
|------|---------|---------|
| `GET /api/rooms` | 返回**所有** LIVE 房间，无过滤（RoomController:88） | 应用 applyCircleFilter |
| `GET /api/rooms/{roomId}` | 无任何可见性校验（RoomController:67 → getRoomById） | 应用 applyCircleFilterSingle |
| `GET /api/rooms/{roomId}/seats` | 无校验 | 需校验 |
| `POST /api/rooms/{roomId}/join` | `RoomMemberService` 中"circle"出现 **0 次**，完全不校验圈身份 | 需 checkJoinCircle |
| `POST /api/rooms/{roomId}/mic-apply` | 无校验 | 需校验 |

**加重因素**：`SecurityConfig:44`
```java
.requestMatchers(HttpMethod.GET, "/api/rooms/**").permitAll()
```
所有房间 GET 接口**匿名可访问**。叠加结果：未登录用户即可拉取全部圈内房间的 roomId、主播、在线人数、房间状态。

**唯一真正生效的拦截**是 `GET /api/rooms/circle/{circleId}`（RoomService:231-251，`getCircleRooms` 校验成员身份）。但这要求客户端必须使用这个专用端点；`GET /api/rooms` 已经把数据全部吐出去了。

**结论**：第一级拦截（CIRCLE_ONLY 完全不可见）在实际上不成立。这是当前项目最大的单点风险。

---

### H2. Flyway 从未启用 —— V1–V8 迁移脚本是死文件
**严重级别: 高（基础设施）**

`pom.xml` 中**没有 flyway-core 依赖**（全文搜索 "flyway" = 0 命中）。`application.yml:30` 使用：
```yaml
jpa:
  hibernate:
    ddl-auto: update
```
即：**表结构完全由 Hibernate 从实体反推生成**，`db/migration/V1__*.sql` ~ `V8__*.sql` 从未执行过。

连锁影响：
1. 迁移 SQL 中的索引（如 V8 的 `idx_circle_members_tier (circle_id, tier, is_active)`）从未创建 —— 实体注解里也没有对应 `@Index`，所以按 tier 查询走全表扫描
2. V8 的 `DEFAULT 1 NOT NULL` 回填逻辑不生效，实际默认值来自实体的 `@Builder.Default tier = 1`
3. 生产环境的 schema 演进不可复现、不可审计 —— 换机器重建数据库结果不可控
4. 迁移 SQL 与实体存在漂移（见 H3、H6）

---

### H3. "一人一圈"无数据库层约束，且迁移 SQL 使用非法 MySQL 语法
**严重级别: 高（数据一致性）**

- V5 只建了 `UNIQUE KEY uk_circle_user (circle_id, user_id)` —— 这是"每圈每人一条记录"，**不是**"每人一个圈"
- README:502 声称的 `UNIQUE INDEX idx_user_active (user_id, is_active) WHERE is_active = true` **从未创建**
- **MySQL 8.0 不支持部分唯一索引（WHERE 子句）**，这是 MariaDB 语法 —— 即使启用 Flyway 该语句也会报错
- `V5:152-178` 使用了 `ADD COLUMN IF NOT EXISTS`，同样是 MariaDB 专有语法，MySQL 8.0 会直接抛 SQL 语法错误

**并发漏洞**：`addMember()` 的逻辑是
```java
deactivateAllByUserId(userId);   // bulk UPDATE，绕过 L1 缓存
// ... 然后 INSERT 新成员
```
两步之间无锁、无唯一约束兜底。两个并发请求（如同时被 A 圈和 B 圈邀请）可产生两条 `isActive=true` 记录。

---

### H4. 退圈时 Redis 缓存不清理 —— 用户可继续看到已离开圈的房间
**严重级别: 高（授权泄漏）**

`CircleInterceptor:68-88` 用 Redis Set `user:circles:{userId}` 作为 `CircleContext.getMyCircles()` 的唯一来源（TTL 300 秒）。

- `CircleService.addToCircleCache`（:496）**只 add，不 remove**
- `addMember()`（:467）调用 `deactivateAllByUserId` 退出旧圈时，**从未调用 `removeFromCircleCache` 移除旧圈 ID**
- `createCircle()`（:84-85）同理

结果：用户离开 A 圈加入 B 圈后，Redis 里仍残留 `A`，最长 300 秒内 `CircleContext.isInCircle(A)` 返回 true → 继续能看到 A 圈的房间。这是"退出即失效"语义的失效。

反之 `leaveCircle`/`removeMember` 正确调用了 `removeFromCircleCache`，说明作者知道要做，但漏了 addMember 路径。

---

### H5. `currentInfoTier` 可写但完全无效（V8 核心概念未实现）
**严重级别: 高（功能空洞）**

- `Circle:74` 定义字段，`CircleService:120` 可更新，编辑圈 UI 可设置
- 但 `CircleTierVisibilityService`（全文 142 行）从未读取它
- `RoomService`（全文 372 行）从未读取它
- 全项目可见性判断**只使用成员个人 `tier`**

即：README 里"圈的信息层级 currentInfoTier = 11"这一整套叙事（第 130-207 行）在实现中是**纯数字摆设**，对任何过滤逻辑零影响。

---

### H6. README 声称 V8 已建的 `expiresAt` / `previousCircleId` 根本不存在
**严重级别: 高（文档与实现脱节）**

`README.md:418-427` 的 `CircleMember` 模型声明包含：
```
expiresAt:      LocalDateTime  // 游学到期时间
previousCircleId: String       // 来源圈
```

实际核查：
- **V8 迁移脚本只有 2 条 ALTER**（加 `tier`、加 `current_info_tier`），无这两个字段
- **`CircleMember` 实体（74 行全文）无这两个字段**

README 把"未来计划"写成了"已实现"。**这直接推翻了 plan.md 中 Phase C 的前提假设**（原写"字段已在 V8 建好"）。

---

## 二、中等问题（MEDIUM）

### M1. `transferOwnership` 不调整 tier —— 新圈主可能失去视野
`CircleService:317-344` 只改 `memberRole` 和 `circle.ownerId`，**不动 tier**。
- 新圈主若原 tier=1，其 `tier` 仍是 1
- 当前 `filterVisibleMembers` 对 OWNER/ADMIN 有 bypass（:114-122），所以**暂时不崩**
- 但一旦有人改用"按 tier 判断"的实现（Phase B 就要做这件事），新圈主会瞬间看不到任何高层成员
- README 说圈主 Lv.99，实现里只有初始创建时是 99，转让后不成立

### M2. "GM 突破圈层"实现错误
`CircleTierVisibilityService.isGMInCircle`（:114-122）方法名是"是否在圈内是 GM"，实际返回的是：
```java
role == OWNER || role == ADMIN
```
它**完全没查 `RoomGM` 表**。真正的 GM（隐身管理员、非圈成员）拿不到任何 tier bypass。README 的"GM 不受圈层限制"仅对 OWNER/ADMIN 成立。

### M3. `/admin/**` 与 `/api/rooms/**` 一律 permitAll
`SecurityConfig:43-48`
```java
.requestMatchers(HttpMethod.GET, "/api/rooms/**").permitAll()
.requestMatchers("/admin/**").permitAll()
```
整个 Thymeleaf 管理后台路径不强制认证（若 AdminController 内部未自行校验角色，即为匿名后台）。需专项核查 AdminController。

### M4. `updateTier` 缺 `is_active` 条件 + 权限过宽 + 无审计
`CircleMemberRepository:76`
```sql
UPDATE CircleMember cm SET cm.tier = :tier
WHERE cm.circleId = :circleId AND cm.userId = :targetUserId
```
- 无 `AND cm.isActive = true` → 可修改已退圈（软删除）成员的 tier
- `CircleService.setMemberTier` 用 `requireAdminRole`，即 **ADMIN 也能改 tier**，而非仅圈主
- `setMemberTier` 无审计日志（对比 GM 有 GMLogService）
- 改 tier 后不失效任何缓存

### M5. `Circle.tags` 写入非法 JSON
`Circle:60` 声明 `columnDefinition = "JSON"`，`CircleService:78` 写入 `req.getTags().toString()`。
Java `List.toString()` 产出 `[游戏, 王者荣耀]`，**不是合法 JSON**（字符串未加引号），MySQL JSON 列会校验失败或存成畸形值。

### M6. 遮罩 VO 泄漏圈身份
`RoomService.maskRoom:359-371` 保留了 `circleId` 和 `visibilityLevel` 字段。遮罩的目的是让圈外用户"只感知房间存在"，但泄露 `circleId` 等于把圈的内部标识和可见性策略也暴露了。
（注：`maskRoom` 目前是死代码，H1 修复时必须一并修。）

### M7. 圈层可见性规则内部不一致
- `isHiddenByTier`（:46-56）：**无任何 bypass**，纯 `targetTier > viewerTier` 比较，且**全项目零调用**
- `filterVisibleMembers`（:62-87）：OWNER/ADMIN bypass

两条规则语义冲突，未来复用 `isHiddenByTier` 会引入隐性权限提升或收缩。

### M8. 成员列表 N+1 查询
`CircleTierVisibilityService.buildMemberResponses:124-140` 在循环内逐个 `userRepo.findById`。500 人满员圈 = 500 次 DB 往返。

### M9. `@Modifying` 未设 `clearAutomatically`
`CircleMemberRepository:40,47,54,75` 四个 bulk update 都未加 `clearAutomatically = true`。bulk update 绕过 L1 缓存，同一事务内后续 JPQL 读可能拿到脏数据（例如 `addMember` 里 deactivate 后立即 `findByCircleIdAndUserId`）。目前恰好被"重新 save"掩盖，属隐性地雷。

### M10. SRS 回调 secret 有默认值
`application.yml:53` → `srs.secret: ${SRS_SECRET:your-srs-secret-key}`。`/api/srs/**` 是 permitAll，回调确有校验 secret（SrsCallbackService:233），但只要生产未覆盖该环境变量，默认值人人皆知 → 可伪造 on_publish/on_play 回调。

### M11. 重新入圈沿用旧 tier
`addMember`（:474-479）对软删除记录走 `activate()` 复用旧行，**不重置 tier**。成员曾以 tier=50 离开，再加入新圈会带着 50 入场，破坏"新人=第 1 层"的规则。

### M12. 推荐记录表有 SQL 无实体
`circle_recommendations` 在 V5:83-95 建表，但项目无 `CircleRecommendation` 实体/Repository。`CircleRecommendationService` 全程只读 `circleRepo`/`circleMemberRepo`/`userRepo`，**推荐结果从不落库**（V5:88 定义的 PENDING/ACCEPTED/REJECTED 状态机无实现）。

---

## 三、低等问题（LOW）

| 编号 | 位置 | 问题 |
|------|------|------|
| L1 | CircleService:132-133 | 死代码 `findByCircleIdAndIsActiveTrue(null)`，注释自认"workaround"，结果赋给未使用变量，却仍执行一次 DB 查询 |
| L2 | CircleService:423-437 | 每个方法调 `requireUserId()`，在 CircleInterceptor 已加载用户的情况下重复查库 |
| L3 | RoomService:106 | 系统 GM 用户 email 用 `system_gm_{roomId}@olive.internal` 拼接，每次建房间若系统 GM 不存在会新建一条 |
| L4 | Circle:66-69 | `mergedInto` 字段有列但 `CircleMergeService` 是否回填未验证 |
| L5 | Circle 实体 | README 声称的 `vitality` 字段不存在（健康度实际存在 `CircleHealthMetric` 表中，属职责分离，但文档误导） |
| L6 | CircleInterceptor:90-95 | CircleContext 只存 circleIds，**不存用户 tier**，导致每次 tier 判断都要额外查库 |

---

## 四、README 声称 vs 实现实况对照表

| README 声称 | 实现实况 | 判定 |
|---|---|---|
| 三级拦截在 `RoomService` 中逐级拦截 | 过滤方法存在但零调用 | ❌ 未接线 |
| 拉流校验检查圈成员身份 | on_play 有 secret 校验，无圈成员校验 | ⚠️ 部分 |
| 一人一圈：应用层 + 数据库层双约束 | 仅应用层，DB 无约束 | ❌ 缺失 |
| `currentInfoTier` 随圈成长 | 可写，零读取 | ❌ 空转 |
| `CircleMember.expiresAt/previousCircleId` | 字段不存在 | ❌ 文档超前 |
| GM 不受圈层限制 | 仅 OWNER/ADMIN bypass，未查 RoomGM | ⚠️ 实现偏离 |
| Flyway 迁移 V1-V8 | Flyway 未引入依赖 | ❌ 死文件 |
| 升迁/降级预留扩展点 | 确实未实现，符合 README | ✅ 一致 |

---

## 五、修复顺序建议

**第一批（安全，必须立即做）**
1. 把 `applyCircleFilter` / `applyCircleFilterSingle` / `checkJoinCircle` 真正接到 `RoomController` 的 `getLiveRooms` / `getRoom` / `joinRoom` / `getRoomSeats` / `applyForMic`
2. `RoomMemberService.joinRoom` 增加圈身份 + tier 校验
3. 收紧 `SecurityConfig`：`GET /api/rooms/**` 不应整体 permitAll，至少需要认证以便注入 CircleContext
4. 修 `maskRoom` 不泄露 `circleId`/`visibilityLevel`

**第二批（数据一致性）**
5. 引入 Flyway 并让 V1-V8 真正生效；修掉 MariaDB 专有语法（`IF NOT EXISTS`、`WHERE` 部分索引）
6. "一人一圈"改为 MySQL 兼容方案：新增 `users.active_circle_id` + 唯一索引，或加悲观锁 `@Lock(PESSIMISTIC_WRITE)`
7. `addMember` 退旧圈时同步 `removeFromCircleCache` 旧圈 ID
8. `@Modifying` 全部补 `clearAutomatically = true`

**第三批（功能补全）**
9. 实现 `currentInfoTier` 的真实语义，或删掉该字段与 UI（二选一，不要继续空转）
10. `transferOwnership` 同步调整双方 tier
11. `isGMInCircle` 真正查 `RoomGM`
12. `addMember` 复用旧行时重置 tier
13. `Circle.tags` 用 Jackson 序列化

---

## 六、与 plan.md 原计划的偏差

原 Phase A 把"圈系统审计"列为步骤，但没有预见到"三级拦截整体未接线"这个量级的问题。审计结果改变了两件事：

1. **Phase A 的优先级上调为 P0 阻塞项** —— 在 H1 修复前，Phase B（V9 圈层升迁）没有意义，因为 tier 过滤目前只对"成员列表"生效，房间层面 tier 根本不参与判断
2. **Phase C（游学模式）的前提被证伪** —— `expiresAt`/`previousCircleId` 需从零新建，不是"字段已就绪"
