-- ============================================================
-- V7: 圈层风险防护 + 流动性支持
-- ============================================================

-- 用户兴趣标签表
CREATE TABLE IF NOT EXISTS user_interest_tags (
    id              BIGINT PRIMARY KEY AUTO_INCREMENT,
    user_id         BIGINT NOT NULL,
    tag             VARCHAR(64) NOT NULL,
    weight          DECIMAL(5,4) DEFAULT 1.0,
    source          VARCHAR(20) DEFAULT 'MANUAL',
    FOREIGN KEY (user_id) REFERENCES users(id),
    UNIQUE KEY uk_user_tag (user_id, tag),
    INDEX idx_interest_tag (tag)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 圈推荐记录表扩展
ALTER TABLE circle_recommendations ADD COLUMN IF NOT EXISTS respond_time DATETIME;
ALTER TABLE circle_recommendations ADD COLUMN IF NOT EXISTS expire_time DATETIME;
ALTER TABLE circle_recommendations ADD COLUMN IF NOT EXISTS score INT DEFAULT 0;

-- 圈流动事件表添加字段
ALTER TABLE circle_flow_events ADD COLUMN IF NOT EXISTS reversible BOOLEAN DEFAULT TRUE;
ALTER TABLE circle_flow_events ADD COLUMN IF NOT EXISTS rollback_deadline DATETIME;

-- 评论表增加刷新标记
ALTER TABLE comments ADD COLUMN IF NOT EXISTS circle_snapshot_time DATETIME;
ALTER TABLE comments ADD COLUMN IF NOT EXISTS circle_refresh_needed BOOLEAN DEFAULT FALSE;

-- 用户表增加默认头像字段
ALTER TABLE users ADD COLUMN IF NOT EXISTS default_avatar VARCHAR(255) DEFAULT '/default/anonymous.png';
