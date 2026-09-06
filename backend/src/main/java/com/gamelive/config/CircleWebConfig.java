package com.gamelive.config;

import com.gamelive.circle.CircleInterceptor;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * 注册圈层拦截器 —— 仅对涉圈路径生效，不影响其他接口性能
 */
@Configuration
@RequiredArgsConstructor
public class CircleWebConfig implements WebMvcConfigurer {

    private final CircleInterceptor circleInterceptor;

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(circleInterceptor)
            .addPathPatterns(
                "/api/rooms/**",
                "/api/forum/**",
                "/api/circles/**",
                "/api/share/**"
            );
    }
}
