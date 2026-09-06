-- ============================================================
-- V5: Olive 圈层系统 — 数据库迁移
-- 圈（Circle）是 Olive 的核心隔离单元，O 即圈之意
-- ============================================================

-- ============================================================
-- 圈定义表：每个圈是一个独立的可见性空间
-- ============================================================
CREATE TABLE IF NOT EXISTS `circles` (
    `id`            BIGINT PRIMARY KEY AUTO_INCREMENT,
    `circle_id`     VARCHAR(64) UNIQUE NOT NULL COMMENT '业务圈 ID（如 CIR_20250101_001）',
    `name`          VARCHAR(128) NOT NULL COMMENT '圈名称',
    `description`   VARCHAR(500) COMMENT '圈描述',
    `owner_id`      BIGINT NOT NULL COMMENT '圈主（创建者）用户 ID',
    `circle_type`   VARCHAR(20) NOT NULL DEFAULT 'PRIVATE' COMMENT 'PRIVATE/SEMI/PUBLIC',
    -- PRIVATE  = 第一级拦截，圈外完全不可见
    -- SEMI     = 第二级拦截，圈外可感知但不可查看内容
    -- PUBLIC   = 无圈层限制（官方公共空间等）
    `max_members`   INT NOT NULL DEFAULT 500 COMMENT '最大成员数',
    `invite_mode`   VARCHAR(20) NOT NULL DEFAULT 'INVITE_ONLY' COMMENT 'INVITE_ONLY/APPLY/OPEN',
    `avatar`        VARCHAR(255) COMMENT '圈头像 URL',
    `tags`          JSON COMMENT '圈标签列表（JSON 数组）',
    `is_active`     TINYINT(1) NOT NULL DEFAULT 1,
    `merged_into`   VARCHAR(64) COMMENT '合并目标圈 ID（被合并后记录）',
    `create_time`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `update_time`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX `idx_owner` (`owner_id`),
    INDEX `idx_type`  (`circle_type`),
    INDEX `idx_active` (`is_active`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈定义表';


-- ============================================================
-- 圈成员表：记录哪些用户属于哪个圈
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_members` (
    `id`            BIGINT PRIMARY KEY AUTO_INCREMENT,
    `circle_id`     VARCHAR(64) NOT NULL COMMENT '圈 ID',
    `user_id`       BIGINT NOT NULL COMMENT '用户 ID',
    `member_role`   VARCHAR(20) NOT NULL DEFAULT 'MEMBER' COMMENT 'OWNER/ADMIN/MEMBER',
    `join_time`     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `invited_by`    BIGINT COMMENT '邀请人用户 ID（NULL 表示主动申请）',
    `is_active`     TINYINT(1) NOT NULL DEFAULT 1,
    UNIQUE KEY `uk_circle_user` (`circle_id`, `user_id`),
    INDEX `idx_user_circles` (`user_id`, `is_active`),
    INDEX `idx_circle_members` (`circle_id`, `is_active`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈成员表';


-- ============================================================
-- 圈申请表：用户申请加入圈的记录
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_applications` (
    `id`            BIGINT PRIMARY KEY AUTO_INCREMENT,
    `application_id` VARCHAR(64) UNIQUE NOT NULL,
    `circle_id`     VARCHAR(64) NOT NULL,
    `applicant_id`  BIGINT NOT NULL COMMENT '申请人用户 ID',
    `message`       VARCHAR(200) COMMENT '申请理由',
    `status`        VARCHAR(20) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/APPROVED/REJECTED',
    `reviewed_by`   BIGINT COMMENT '审核人用户 ID',
    `review_time`   DATETIME,
    `create_time`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_circle` (`circle_id`, `status`),
    INDEX `idx_applicant` (`applicant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈加入申请表';


-- ============================================================
-- 圈标签表（独立行存储，便于检索）
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_tags` (
    `id`        BIGINT PRIMARY KEY AUTO_INCREMENT,
    `circle_id` VARCHAR(64) NOT NULL,
    `tag`       VARCHAR(64) NOT NULL,
    UNIQUE KEY `uk_circle_tag` (`circle_id`, `tag`),
    INDEX `idx_tag` (`tag`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈标签表';


-- ============================================================
-- 圈推荐记录表
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_recommendations` (
    `id`             BIGINT PRIMARY KEY AUTO_INCREMENT,
    `user_id`        BIGINT NOT NULL,
    `circle_id`      VARCHAR(64) NOT NULL,
    `circle_name`    VARCHAR(128),
    `recommend_type` VARCHAR(30) NOT NULL COMMENT 'SYSTEM_RECOMMEND/SOCIAL_RECOMMEND/TAG_MATCH/OWNER_INVITE/MERGE_MIGRATE',
    `status`         VARCHAR(20) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/ACCEPTED/REJECTED/EXPIRED',
    `create_time`    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `respond_time`   DATETIME,
    `expire_time`    DATETIME,
    INDEX `idx_user_status` (`user_id`, `status`),
    INDEX `idx_circle` (`circle_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈推荐记录表';


-- ============================================================
-- 圈健康度指标表（每日统计）
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_health_metrics` (
    `id`                    BIGINT PRIMARY KEY AUTO_INCREMENT,
    `circle_id`             VARCHAR(64) NOT NULL,
    `metric_date`           DATE NOT NULL,
    `total_members`         INT NOT NULL DEFAULT 0,
    `active_members_1d`     INT NOT NULL DEFAULT 0,
    `active_members_7d`     INT NOT NULL DEFAULT 0,
    `new_posts_1d`          INT NOT NULL DEFAULT 0,
    `new_posts_7d`          INT NOT NULL DEFAULT 0,
    `new_comments_1d`       INT NOT NULL DEFAULT 0,
    `total_interactions_1d` INT NOT NULL DEFAULT 0,
    `live_rooms_1d`         INT NOT NULL DEFAULT 0,
    `new_joins_7d`          INT NOT NULL DEFAULT 0,
    `left_members_7d`       INT NOT NULL DEFAULT 0,
    `churn_rate_7d`         DECIMAL(5,4) NOT NULL DEFAULT 0,
    `health_score`          INT NOT NULL DEFAULT 100,
    `health_level`          VARCHAR(20) NOT NULL DEFAULT 'HEALTHY' COMMENT 'THRIVING/HEALTHY/DECLINING/CRITICAL/DEAD',
    `create_time`           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY `uk_circle_date` (`circle_id`, `metric_date`),
    INDEX `idx_health` (`health_level`, `metric_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈健康度指标表';


-- ============================================================
-- 圈流动事件表（圈合并/拆分/迁移的审计日志）
-- ============================================================
CREATE TABLE IF NOT EXISTS `circle_flow_events` (
    `id`                BIGINT PRIMARY KEY AUTO_INCREMENT,
    `event_id`          VARCHAR(64) UNIQUE NOT NULL,
    `event_type`        VARCHAR(30) NOT NULL COMMENT 'MERGE/SPLIT/ABSORB/MIGRATE_USERS/INJECT_USERS/DISSOLVE/RECOMMEND',
    `source_circle_id`  VARCHAR(64),
    `target_circle_id`  VARCHAR(64),
    `affected_user_ids` JSON COMMENT '受影响用户 ID 列表（用于回滚）',
    `operator_id`       BIGINT,
    `operator_type`     VARCHAR(20) COMMENT 'SYSTEM/ADMIN/OWNER',
    `reason`            VARCHAR(500),
    `status`            VARCHAR(20) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/APPROVED/EXECUTING/COMPLETED/FAILED/ROLLED_BACK',
    `reversible`        TINYINT(1) NOT NULL DEFAULT 1,
    `rollback_deadline` DATETIME COMMENT '回滚截止时间（7天内可撤销）',
    `execute_time`      DATETIME,
    `complete_time`     DATETIME,
    `create_time`       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_source` (`source_circle_id`),
    INDEX `idx_target` (`target_circle_id`),
    INDEX `idx_type_status` (`event_type`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='圈流动事件审计表';


-- ============================================================
-- 用户表：追加圈层字段
-- ============================================================
ALTER TABLE `users`
    ADD COLUMN IF NOT EXISTS `primary_circle_id` VARCHAR(64) DEFAULT NULL COMMENT '主圈 ID',
    ADD COLUMN IF NOT EXISTS `circle_visibility`  VARCHAR(20) NOT NULL DEFAULT 'NORMAL' COMMENT 'NORMAL/GLOBAL/ISOLATED';
-- circle_visibility:
--   NORMAL   = 受圈层规则约束（默认）
--   GLOBAL   = 超级管理员，可见所有内容
--   ISOLATED = 被完全隔离，看不到任何圈的内容


-- ============================================================
-- 房间表：追加圈归属字段
-- ============================================================
ALTER TABLE `rooms`
    ADD COLUMN IF NOT EXISTS `circle_id`        VARCHAR(64) DEFAULT NULL COMMENT '所属圈 ID（NULL = 公开房间）',
    ADD COLUMN IF NOT EXISTS `visibility_level` VARCHAR(20) NOT NULL DEFAULT 'PUBLIC' COMMENT 'CIRCLE_ONLY/CIRCLE_MASK/PUBLIC';
-- visibility_level:
--   CIRCLE_ONLY  = 仅圈内可见（第一级拦截）
--   CIRCLE_MASK  = 圈外可感知但内容遮罩（第二级拦截）
--   PUBLIC       = 所有人可见


-- ============================================================
-- 论坛帖子表：追加圈归属字段
-- ============================================================
ALTER TABLE `forum_posts`
    ADD COLUMN IF NOT EXISTS `circle_id`  VARCHAR(64) DEFAULT NULL COMMENT '所属圈 ID（NULL = 公开帖子）',
    ADD COLUMN IF NOT EXISTS `visibility` VARCHAR(20) NOT NULL DEFAULT 'PUBLIC' COMMENT 'CIRCLE_ONLY/CIRCLE_MASK/PUBLIC';
