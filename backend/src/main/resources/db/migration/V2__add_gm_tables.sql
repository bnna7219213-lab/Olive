-- ============================================
-- Olive V1.0: GM 隐形管理员系统数据库脚本
-- ============================================
-- 执行前请备份数据库
-- 执行方式: mysql -u root -p your_database < V2__add_gm_tables.sql
-- ============================================

-- 1. 房间GM表
CREATE TABLE IF NOT EXISTS `room_gms` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `room_id` VARCHAR(64) NOT NULL COMMENT '房间ID',
    `user_id` BIGINT NOT NULL COMMENT 'GM用户ID',
    `gm_type` VARCHAR(20) NOT NULL DEFAULT 'SYSTEM' COMMENT 'GM类型: SYSTEM/ADMIN/ANCHOR/APPOINTED',
    `permissions` VARCHAR(500) COMMENT '权限JSON数组',
    `appointed_by` BIGINT COMMENT '任命者用户ID',
    `effective_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生效时间',
    `expire_time` DATETIME COMMENT '失效时间，NULL表示永久',
    `enabled` BOOLEAN NOT NULL DEFAULT TRUE COMMENT '是否启用',
    `create_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    UNIQUE KEY `uk_room_user` (`room_id`, `user_id`),
    KEY `idx_room_gms_room` (`room_id`),
    KEY `idx_room_gms_user` (`user_id`),
    KEY `idx_room_gms_expire` (`expire_time`),
    
    CONSTRAINT `fk_room_gms_room` FOREIGN KEY (`room_id`) REFERENCES `rooms`(`room_id`) ON DELETE CASCADE,
    CONSTRAINT `fk_room_gms_user` FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_room_gms_appointed` FOREIGN KEY (`appointed_by`) REFERENCES `users`(`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='房间GM管理表';

-- 2. 用户限制表
CREATE TABLE IF NOT EXISTS `user_restrictions` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `user_id` BIGINT NOT NULL COMMENT '被限制用户ID',
    `room_id` VARCHAR(64) NOT NULL COMMENT '房间ID',
    `gm_id` BIGINT COMMENT '执行限制的GM ID',
    `restriction_type` VARCHAR(30) NOT NULL COMMENT '限制类型: MUTE/BAN_GIFT/BAN_MIC/KICK/BAN_ENTER/REDUCE_PRIORITY',
    `reason` VARCHAR(500) COMMENT '限制原因',
    `start_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '限制开始时间',
    `expire_time` DATETIME COMMENT '限制到期时间，NULL表示永久',
    `lifted` BOOLEAN NOT NULL DEFAULT FALSE COMMENT '是否已解除',
    `lifted_by` BIGINT COMMENT '解除者用户ID',
    `lifted_time` DATETIME COMMENT '解除时间',
    `create_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    KEY `idx_restrictions_user` (`user_id`),
    KEY `idx_restrictions_room` (`room_id`),
    KEY `idx_restrictions_expire` (`expire_time`),
    KEY `idx_restrictions_type` (`restriction_type`),
    KEY `idx_restrictions_gm` (`gm_id`),
    
    CONSTRAINT `fk_restrictions_user` FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_restrictions_room` FOREIGN KEY (`room_id`) REFERENCES `rooms`(`room_id`) ON DELETE CASCADE,
    CONSTRAINT `fk_restrictions_gm` FOREIGN KEY (`gm_id`) REFERENCES `room_gms`(`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_restrictions_lifted` FOREIGN KEY (`lifted_by`) REFERENCES `users`(`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='用户房间限制表';

-- 3. 房间成员表
CREATE TABLE IF NOT EXISTS `room_members` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `room_id` VARCHAR(64) NOT NULL COMMENT '房间ID',
    `user_id` BIGINT NOT NULL COMMENT '用户ID',
    `member_type` VARCHAR(20) NOT NULL DEFAULT 'NORMAL' COMMENT '成员类型: NORMAL/ANCHOR/VIP/GM',
    `is_invisible` BOOLEAN NOT NULL DEFAULT FALSE COMMENT '是否对普通用户隐身',
    `join_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '加入时间',
    `last_active_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '最后活跃时间',
    `total_online_seconds` BIGINT NOT NULL DEFAULT 0 COMMENT '累计在线时长(秒)',
    `is_online` BOOLEAN NOT NULL DEFAULT TRUE COMMENT '是否在线',
    `left_by_user` BOOLEAN NOT NULL DEFAULT TRUE COMMENT '是否主动离开(FALSE表示被踢)',
    `join_source` VARCHAR(20) DEFAULT 'LIST' COMMENT '加入来源: LIST/SHARE/QR_CODE',
    
    UNIQUE KEY `uk_room_member` (`room_id`, `user_id`),
    KEY `idx_room_members_room` (`room_id`),
    KEY `idx_room_members_user` (`user_id`),
    KEY `idx_room_members_online` (`is_online`),
    
    CONSTRAINT `fk_room_members_room` FOREIGN KEY (`room_id`) REFERENCES `rooms`(`room_id`) ON DELETE CASCADE,
    CONSTRAINT `fk_room_members_user` FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='房间成员表';

-- ============================================
-- 索引优化建议（在数据量大时可选择性添加）
-- ============================================

-- 如果需要按房间查询所有成员（包括隐身）
-- CREATE INDEX idx_room_members_all ON room_members(room_id, is_online, is_invisible);

-- 如果需要统计各房间的GM数量
-- CREATE INDEX idx_room_gms_count ON room_gms(room_id, enabled, gm_type);

-- ============================================
-- 测试数据示例（可选执行）
-- ============================================

-- -- 为测试房间创建系统GM
-- INSERT INTO room_gms (room_id, user_id, gm_type, permissions, effective_time, enabled)
-- SELECT 'room_test123', u.id, 'SYSTEM', 
--        '[\"KICK\", \"MUTE\", \"BAN_GIFT\", \"BAN_MIC\", \"VIEW_HIDDEN\", \"BAN_ENTER\"]',
--        NOW(), TRUE
-- FROM users u WHERE u.username = 'system_gm_olive';

-- ============================================
-- 回滚脚本（如需回滚执行此部分）
-- ============================================
-- DROP TABLE IF EXISTS `room_members`;
-- DROP TABLE IF EXISTS `user_restrictions`;
-- DROP TABLE IF EXISTS `room_gms`;
