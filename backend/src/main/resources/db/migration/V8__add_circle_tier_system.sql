-- ============================================================
-- V8: 圈层系统 - 添加圈层（Tier）概念
-- 
-- 圈层概念：
-- - 圈内成员有层级之分，新人入圈默认为 1 层
-- - 层 N 可以看见 1..N 层的内容和成员（累加可见）
-- - 层 N 看不见 N+1 及以上层的内容和成员
-- - GM 不受圈层限制，可见全体
-- ============================================================

-- 1. circle_members 表：添加 tier 字段
ALTER TABLE circle_members
    ADD COLUMN tier INT DEFAULT 1 NOT NULL COMMENT '圈层等级（1=最低级，新人默认）';

-- 指标优化：按 tier 查询性能
CREATE INDEX idx_circle_members_tier ON circle_members (circle_id, tier, is_active);

-- 2. circles 表：添加当前圈信息层级
ALTER TABLE circles
    ADD COLUMN current_info_tier INT DEFAULT 1 NOT NULL COMMENT '圈当前信息保密层级（内容最高可见层）';
