package com.gamelive.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/**
 * 创建帖子请求
 */
@Data
public class CreatePostRequest {

    @NotBlank(message = "标题不能为空")
    @Size(min = 1, max = 200, message = "标题长度在1-200个字符之间")
    private String title;

    @NotBlank(message = "内容不能为空")
    @Size(max = 10000, message = "内容不能超过10000个字符")
    private String content;

    private String category; // LIFE, TECH, GAME, TALK, ANNOUNCEMENT

    private List<String> imageUrls;

    private Integer reward; // 打赏金额，null表示关闭打赏
}
