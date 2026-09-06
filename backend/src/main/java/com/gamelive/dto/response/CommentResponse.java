package com.gamelive.dto.response;

import com.gamelive.entity.PostComment;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 评论响应
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CommentResponse {

    private Long id;
    private Long postId;
    private Long userId;
    private String authorNickname;
    private String authorAvatar;
    private Long parentId;
    private Long replyToUserId;
    private String replyToNickname;
    private String content;
    private String status;
    private Integer likeCount;
    private Boolean isLiked;
    private LocalDateTime createdAt;
    private List<CommentResponse> replies; // 子评论

    public static CommentResponse fromEntity(PostComment comment) {
        CommentResponse response = CommentResponse.builder()
                .id(comment.getId())
                .postId(comment.getPostId())
                .userId(comment.getUserId())
                .authorNickname(comment.getAuthor() != null ? comment.getAuthor().getNickname() : "未知用户")
                .authorAvatar(comment.getAuthor() != null ? comment.getAuthor().getAvatar() : null)
                .parentId(comment.getParentId())
                .replyToUserId(comment.getReplyToUserId())
                .replyToNickname(comment.getReplyToUser() != null ? comment.getReplyToUser().getNickname() : null)
                .content(comment.getContent())
                .status(comment.getStatus().name())
                .likeCount(comment.getLikeCount())
                .isLiked(false)
                .createdAt(comment.getCreatedAt())
                .build();
        return response;
    }

    public CommentResponse withLikeStatus(boolean isLiked) {
        this.isLiked = isLiked;
        return this;
    }
}
