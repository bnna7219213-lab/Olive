package com.gamelive.circle;

import java.util.Collections;
import java.util.Set;

/**
 * 圈层上下文管理器 —— 线程级别存储当前用户的圈归属信息
 *
 * <p>生命周期：</p>
 * <ul>
 *   <li>请求开始（preHandle）：写入 CircleContext</li>
 *   <li>请求结束（afterCompletion）：清除 CircleContext（防止 ThreadLocal 泄露）</li>
 * </ul>
 */
public final class CircleContext {

    private static final ThreadLocal<CircleInfo> CONTEXT = new ThreadLocal<>();

    private CircleContext() {}

    public static void set(CircleInfo info) {
        CONTEXT.set(info);
    }

    public static CircleInfo get() {
        return CONTEXT.get();
    }

    public static void clear() {
        CONTEXT.remove();
    }

    // ============================================================
    // 便捷方法
    // ============================================================

    /**
     * 判断当前用户是否在指定圈内
     */
    public static boolean isInCircle(String circleId) {
        CircleInfo info = get();
        if (info == null) return false;
        if (info.getVisibility() == UserVisibility.GLOBAL)   return true;
        if (info.getVisibility() == UserVisibility.ISOLATED) return false;
        return info.getCircleIds().contains(circleId);
    }

    /**
     * 获取当前用户所有圈 ID（安全版，无论是否初始化都不会 NPE）
     */
    public static Set<String> getMyCircles() {
        CircleInfo info = get();
        if (info == null) return Collections.emptySet();
        return info.getCircleIds();
    }

    /**
     * 当前用户是否为超管
     */
    public static boolean isGlobal() {
        CircleInfo info = get();
        return info != null && info.getVisibility() == UserVisibility.GLOBAL;
    }

    /**
     * 当前用户是否被隔离
     */
    public static boolean isIsolated() {
        CircleInfo info = get();
        return info != null && info.getVisibility() == UserVisibility.ISOLATED;
    }

    /**
     * 当前用户 ID（可能为 null，如未登录的公开接口）
     */
    public static Long getUserId() {
        CircleInfo info = get();
        return info == null ? null : info.getUserId();
    }
}
