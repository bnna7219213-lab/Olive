-- V3: 论坛功能数据库表

-- 论坛帖子表
CREATE TABLE IF NOT EXISTS forum_posts (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    title VARCHAR(200) NOT NULL,
    content TEXT,
    category VARCHAR(50),
    image_urls TEXT COMMENT 'JSON数组存储多张图片',
    status VARCHAR(20) NOT NULL DEFAULT 'NORMAL',
    view_count INT DEFAULT 0,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    reward INT COMMENT '打赏金额，null表示关闭打赏',
    is_pinned BOOLEAN DEFAULT FALSE,
    is_essence BOOLEAN DEFAULT FALSE,
    last_comment_time BIGINT COMMENT '最后评论时间戳',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_post_user (user_id),
    INDEX idx_post_created (created_at),
    INDEX idx_post_category (category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='论坛帖子表';

-- 帖子评论表
CREATE TABLE IF NOT EXISTS post_comments (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    post_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    parent_id BIGINT COMMENT '父评论ID，用于回复',
    reply_to_user_id BIGINT COMMENT '回复的用户ID',
    content TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'NORMAL',
    like_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_comment_post (post_id),
    INDEX idx_comment_user (user_id),
    INDEX idx_comment_parent (parent_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='帖子评论表';

-- 帖子/评论点赞表
CREATE TABLE IF NOT EXISTS post_likes (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    target_id BIGINT NOT NULL,
    target_type VARCHAR(20) NOT NULL COMMENT 'POST 或 COMMENT',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_like_post (target_id, target_type),
    INDEX idx_like_user (user_id),
    UNIQUE KEY uk_user_target (user_id, target_id, target_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='帖子/评论点赞表';

-- 帖子收藏表
CREATE TABLE IF NOT EXISTS post_collections (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    post_id BIGINT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_collection_user (user_id),
    UNIQUE KEY uk_user_post (user_id, post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='帖子收藏表';
