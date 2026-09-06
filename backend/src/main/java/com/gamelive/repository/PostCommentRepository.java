package com.gamelive.repository;

import com.gamelive.entity.PostComment;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

/**
 * 帖子评论Repository
 */
@Repository
public interface PostCommentRepository extends JpaRepository<PostComment, Long> {

    /**
     * 查询帖子的评论（只查顶级评论）
     */
    Page<PostComment> findByPostIdAndParentIdIsNullAndStatusOrderByCreatedAtAsc(
            Long postId, PostComment.CommentStatus status, Pageable pageable);

    /**
     * 查询评论的所有子回复
     */
    List<PostComment> findByParentIdAndStatusOrderByCreatedAtAsc(
            Long parentId, PostComment.CommentStatus status);

    /**
     * 查询用户的所有评论
     */
    Page<PostComment> findByUserIdAndStatusOrderByCreatedAtDesc(
            Long userId, PostComment.CommentStatus status, Pageable pageable);

    /**
     * 批量查询子评论
     */
    @Query("SELECT c FROM PostComment c WHERE c.parentId IN :parentIds AND c.status = 'NORMAL' ORDER BY c.createdAt ASC")
    List<PostComment> findByParentIds(@Param("parentIds") List<Long> parentIds);

    /**
     * 增加点赞数
     */
    @Modifying
    @Query("UPDATE PostComment c SET c.likeCount = c.likeCount + 1 WHERE c.id = :commentId")
    void incrementLikeCount(@Param("commentId") Long commentId);

    /**
     * 减少点赞数
     */
    @Modifying
    @Query("UPDATE PostComment c SET c.likeCount = c.likeCount - 1 WHERE c.id = :commentId AND c.likeCount > 0")
    void decrementLikeCount(@Param("commentId") Long commentId);

    /**
     * 统计用户评论数
     */
    long countByUserIdAndStatus(Long userId, PostComment.CommentStatus status);
}
