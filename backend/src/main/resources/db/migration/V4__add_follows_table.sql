-- V4: 添加关注表
CREATE TABLE IF NOT EXISTS `follows` (
  `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
  `follower_id` VARCHAR(64) NOT NULL COMMENT '关注者ID',
  `following_id` VARCHAR(64) NOT NULL COMMENT '被关注者ID',
  `created_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY `uk_follow` (`follower_id`, `following_id`),
  INDEX `idx_follower` (`follower_id`),
  INDEX `idx_following` (`following_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- V5: 添加直播历史表
CREATE TABLE IF NOT EXISTS `live_history` (
  `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
  `room_id` VARCHAR(64) NOT NULL COMMENT '房间ID',
  `user_id` VARCHAR(64) NOT NULL COMMENT '用户ID',
  `title` VARCHAR(255) COMMENT '直播标题',
  `cover_url` VARCHAR(512) COMMENT '封面URL',
  `live_type` VARCHAR(32) DEFAULT 'voice' COMMENT '直播类型: voice/video',
  `peak_viewers` INT DEFAULT 0 COMMENT '峰值观众数',
  `total_duration` INT DEFAULT 0 COMMENT '总时长(秒)',
  `started_at` DATETIME COMMENT '开始时间',
  `ended_at` DATETIME COMMENT '结束时间',
  `created_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
  INDEX `idx_user` (`user_id`),
  INDEX `idx_started` (`started_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 添加论坛帖子作者ID索引（如果还没有的话）
ALTER TABLE `forum_posts` ADD INDEX IF NOT EXISTS `idx_author` (`author_id`);
