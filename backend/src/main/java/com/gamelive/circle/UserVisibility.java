package com.gamelive.circle;

/**
 * 用户全局可见性级别
 * 超过圈层粒度的特殊身份标记
 */
public enum UserVisibility {
    /** 普通用户：受圈层规则约束（默认） */
    NORMAL,
    /** 超级管理员：可见所有内容，不受圈层限制 */
    GLOBAL,
    /** 被隔离用户：看不到任何圈的内容 */
    ISOLATED
}
