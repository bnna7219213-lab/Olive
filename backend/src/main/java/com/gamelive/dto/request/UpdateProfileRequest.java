package com.gamelive.dto.request;

import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 更新用户资料请求
 */
@Data
public class UpdateProfileRequest {

    @Size(min = 1, max = 50, message = "昵称长度在1-50个字符之间")
    private String nickname;

    @Size(max = 200, message = "个人简介不超过200个字符")
    private String bio;

    private String gender; // male, female, secret

    private String birthday;

    private String location;
}
