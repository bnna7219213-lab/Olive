package com.gamelive.circle;

import lombok.AllArgsConstructor;
import lombok.Data;
import java.util.Set;

/**
 * 圈层上下文信息 —— 随请求线程传播
 */
@Data
@AllArgsConstructor
public class CircleInfo {

    /** 当前请求用户 ID */
    private Long userId;

    /** 用户所属的所有活跃圈 ID 集合 */
    private Set<String> circleIds;

    /** 用户全局可见性级别 */
    private UserVisibility visibility;
}
