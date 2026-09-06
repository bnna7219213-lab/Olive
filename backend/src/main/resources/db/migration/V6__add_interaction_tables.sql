-- ============================================================
-- V6: 增加帖子和互动表 + 圈投影支持
-- ============================================================

-- 帖子表
CREATE TABLE IF NOT EXISTS posts (
    id              BIGINT PRIMARY KEY AUTO_INCREMENT,
    post_id         VARCHAR(64) UNIQUE NOT NULL,
    circle_id       VARCHAR(64),
    author_id       BIGINT NOT NULL,
    title           VARCHAR(200),
    content         TEXT,
    media_urls      JSON,
    visibility      VARCHAR(20) DEFAULT 'CIRCLE_ONLY',
    is_deleted      BOOLEAN DEFAULT FALSE,
    create_time     DATETIME DEFAULT CURRENT_TIMESTAMP,
    update_time     DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (circle_id) REFERENCES circles(circle_id),
    FOREIGN KEY (author_id) REFERENCES users(id),
    INDEX idx_post_circle (circle_id),
    INDEX idx_post_author (author_id),
    INDEX idx_post_visibility (visibility, is_deleted)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 评论表（含圈归属快照）
CREATE TABLE IF NOT EXISTS comments (
    id                  BIGINT PRIMARY KEY AUTO_INCREMENT,
    comment_id          VARCHAR(64) UNIQUE NOT NULL,
    post_id             VARCHAR(64) NOT NULL,
    author_id           BIGINT NOT NULL,
    content             TEXT NOT NULL,
    parent_id           VARCHAR(64),
    author_circle_ids   JSON COMMENT '评论者发表时所属的圈列表快照',
    is_author_comment   BOOLEAN DEFAULT FALSE COMMENT '是否为帖子作者本人评论（始终可见）',
    is_deleted          BOOLEAN DEFAULT FALSE,
    create_time         DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts(post_id),
    FOREIGN KEY (author_id) REFERENCES users(id),
    INDEX idx_comment_post (post_id),
    INDEX idx_comment_author (author_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 点赞表（含圈归属快照）
CREATE TABLE IF NOT EXISTS likes (
    id              BIGINT PRIMARY KEY AUTO_INCREMENT,
    target_type     VARCHAR(20) NOT NULL COMMENT 'POST / COMMENT',
    target_id       VARCHAR(64) NOT NULL,
    user_id         BIGINT NOT NULL,
    user_circle_ids JSON COMMENT '点赞时所属圈（快照）',
    create_time     DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_target_user (target_type, target_id, user_id),
    INDEX idx_likes_target (target_type, target_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 关注表（含圈归属快照）
CREATE TABLE IF NOT EXISTS follows (
    id                  BIGINT PRIMARY KEY AUTO_INCREMENT,
    follower_id         BIGINT NOT NULL,
    following_id        BIGINT NOT NULL,
    follower_circle_ids JSON COMMENT '关注时所属圈（快照）',
    create_time         DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_follow (follower_id, following_id),
    INDEX idx_follower (follower_id),
    INDEX idx_following (following_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 圈内互动计数表
CREATE TABLE IF NOT EXISTS circle_interaction_counts (
    id              BIGINT PRIMARY KEY AUTO_INCREMENT,
    target_type     VARCHAR(20) NOT NULL COMMENT 'POST / COMMENT',
    target_id       VARCHAR(64) NOT NULL,
    circle_id       VARCHAR(64) NOT NULL,
    like_count      INT DEFAULT 0,
    comment_count   INT DEFAULT 0,
    share_count     INT DEFAULT 0,
    UNIQUE KEY uk_target_circle (target_type, target_id, circle_id),
    INDEX idx_cic_target (target_type, target_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 全局互动计数表
CREATE TABLE IF NOT EXISTS global_interaction_counts (
    id              BIGINT PRIMARY KEY AUTO_INCREMENT,
    target_type     VARCHAR(20) NOT NULL COMMENT 'POST / COMMENT',
    target_id       VARCHAR(64) NOT NULL,
    total_likes     INT DEFAULT 0,
    total_comments  INT DEFAULT 0,
    total_shares    INT DEFAULT 0,
    UNIQUE KEY uk_global_target (target_type, target_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 用户表追加大V/官方账号类型字段
ALTER TABLE users ADD COLUMN IF NOT EXISTS account_type VARCHAR(20) DEFAULT 'NORMAL'
    COMMENT 'NORMAL / PUBLIC_V / OFFICIAL / GLOBAL_GM';
