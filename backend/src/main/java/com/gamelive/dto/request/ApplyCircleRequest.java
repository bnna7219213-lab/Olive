package com.gamelive.dto.request;

import lombok.Data;

/**
 * 申请加入圈请求体
 */
@Data
public class ApplyCircleRequest {

    /** 申请理由（可选） */
    private String message;
}
