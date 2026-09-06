package com.gamelive.dto.response;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 后台管理 - 聊天消息响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ChatMessageResponse {

    private Long id;
    private String roomId;
    private String roomName;
    private Long senderId;
    private String senderUsername;
    private String senderNickname;
    private String senderAvatar;
    private String content;
    private String messageType;
    private LocalDateTime createTime;
    private Boolean isGift;
    private String giftName;
    private Integer giftQuantity;
    private Long giftDiamonds;
}
