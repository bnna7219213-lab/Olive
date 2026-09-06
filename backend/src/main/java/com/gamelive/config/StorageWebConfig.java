package com.gamelive.config;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.CacheControl;
import org.springframework.web.servlet.config.annotation.CorsRegistry;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.time.Duration;

/**
 * 本地存储静态资源托管
 *
 * StorageService 把文件写到磁盘后，需要一个 HTTP 入口把它们读回来。
 * 这里把 /uploads/** 映射到 StorageService 的 base-dir，由 Spring 直接流式服务，
 * 不经过任何 Controller，也就没有 OSS 那样的外部请求次数计费。
 *
 * 两个配置必须保持一致：
 * - file.storage.base-url（StorageService 用它拼返回给前端的 URL）
 * - addResourceHandlers 的 pattern（Spring 用它匹配请求路径）
 */
@Configuration
@Slf4j
public class StorageWebConfig implements WebMvcConfigurer {

    @Value("${file.storage.base-dir:./uploads}")
    private String baseDir;

    @Value("${file.storage.base-url:/uploads}")
    private String baseUrl;

    @Value("${file.storage.cors-enabled:true}")
    private boolean corsEnabled;

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        // file: URL 必须以 / 结尾，且路径分隔符必须用 /
        String locations = "file:" + baseDir.replace('\\', '/');
        if (!locations.endsWith("/")) {
            locations += "/";
        }

        String pattern = normalizePattern(baseUrl);

        registry.addResourceHandler(pattern)
                .addResourceLocations(locations)
                // 头像/礼物图标/截图这类小文件按天分目录、文件名带 UUID，
                // 客户端不会复用同一路径加载不同内容，可以放心长缓存
                .setCacheControl(CacheControl.maxAge(Duration.ofDays(7)).cachePublic());

        log.info("本地存储静态资源已托管: {} -> {}", pattern, locations);
    }

    @Override
    public void addCorsMappings(CorsRegistry registry) {
        if (!corsEnabled) {
            return;
        }
        // 前端跨域直接拉取文件地址（房间封面、礼物图标、直播回放）
        registry.addMapping(normalizePattern(baseUrl))
                .allowedOriginPatterns("*")
                .allowedMethods("GET", "HEAD");
    }

    private String normalizePattern(String base) {
        String p = base.endsWith("/") ? base : base + "/";
        return p + "**";
    }
}
