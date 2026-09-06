package com.gamelive.repository;

import com.gamelive.entity.ForumPost;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

/**
 * 论坛帖子Repository
 */
@Repository
public interface ForumPostRepository extends JpaRepository<ForumPost, Long> {

    /**
     * 按分类分页查询帖子
     */
    Page<ForumPost> findByCategoryAndStatusOrderByIsPinnedDescCreatedAtDesc(
            String category, ForumPost.PostStatus status, Pageable pageable);

    /**
     * 按分类查询帖子（不分页，供先过滤再分页使用）
     */
    List<ForumPost> findByCategoryAndStatusOrderByIsPinnedDescCreatedAtDesc(
            String category, ForumPost.PostStatus status);

    /**
     * 查询所有正常帖子（按时间倒序）
     */
    Page<ForumPost> findByStatusOrderByIsPinnedDescCreatedAtDesc(
            ForumPost.PostStatus status, Pageable pageable);

    /**
     * 查询所有正常帖子（不分页）
     */
    List<ForumPost> findByStatusOrderByIsPinnedDescCreatedAtDesc(ForumPost.PostStatus status);

    /**
     * 按用户查询帖子
     */
    Page<ForumPost> findByUserIdAndStatusOrderByCreatedAtDesc(
            Long userId, ForumPost.PostStatus status, Pageable pageable);

    /**
     * 按用户查询帖子（不分页）
     */
    List<ForumPost> findByUserIdAndStatusOrderByCreatedAtDesc(
            Long userId, ForumPost.PostStatus status);

    /**
     * 搜索帖子
     */
    @Query("SELECT p FROM ForumPost p WHERE p.status = 'NORMAL' AND (p.title LIKE %?1% OR p.content LIKE %?1%) ORDER BY p.createdAt DESC")
    Page<ForumPost> searchPosts(String keyword, Pageable pageable);

    /**
     * 搜索帖子（不分页）
     */
    @Query("SELECT p FROM ForumPost p WHERE p.status = 'NORMAL' AND (p.title LIKE %?1% OR p.content LIKE %?1%) ORDER BY p.createdAt DESC")
    List<ForumPost> searchPostsAll(String keyword);

    /**
     * 查询精华帖
     */
    Page<ForumPost> findByIsEssenceTrueAndStatusOrderByCreatedAtDesc(
            ForumPost.PostStatus status, Pageable pageable);

    /**
     * 查询精华帖（不分页）
     */
    List<ForumPost> findByIsEssenceTrueAndStatusOrderByCreatedAtDesc(ForumPost.PostStatus status);

    /**
     * 增加浏览数
     */
    @Modifying
    @Query("UPDATE ForumPost p SET p.viewCount = p.viewCount + 1 WHERE p.id = :postId")
    void incrementViewCount(@Param("postId") Long postId);

    /**
     * 增加点赞数
     */
    @Modifying
    @Query("UPDATE ForumPost p SET p.likeCount = p.likeCount + 1 WHERE p.id = :postId")
    void incrementLikeCount(@Param("postId") Long postId);

    /**
     * 减少点赞数
     */
    @Modifying
    @Query("UPDATE ForumPost p SET p.likeCount = p.likeCount - 1 WHERE p.id = :postId AND p.likeCount > 0")
    void decrementLikeCount(@Param("postId") Long postId);

    /**
     * 增加评论数
     */
    @Modifying
    @Query("UPDATE ForumPost p SET p.commentCount = p.commentCount + 1, p.lastCommentTime = :timestamp WHERE p.id = :postId")
    void incrementCommentCount(@Param("postId") Long postId, @Param("timestamp") Long timestamp);

    /**
     * 减少评论数
     */
    @Modifying
    @Query("UPDATE ForumPost p SET p.commentCount = p.commentCount - 1 WHERE p.id = :postId AND p.commentCount > 0")
    void decrementCommentCount(@Param("postId") Long postId);

    /**
     * 统计用户发帖数
     */
    long countByUserIdAndStatus(Long userId, ForumPost.PostStatus status);
}
