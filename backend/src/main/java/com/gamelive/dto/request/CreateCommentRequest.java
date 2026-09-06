package com.gamelive.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 创建评论请求
 */
@Data
public class CreateCommentRequest {

    @NotBlank(message = "评论内容不能为空")
    @Size(min = 1, max = 2000, message = "评论长度在1-2000个字符之间")
    private String content;

    private Long parentId; // 父评论ID，用于回复

    private Long replyToUserId; // 回复的用户ID
}
