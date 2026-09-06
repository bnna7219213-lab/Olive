package com.gamelive.repository;

import com.gamelive.entity.PostCollection;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 帖子收藏Repository
 */
@Repository
public interface PostCollectionRepository extends JpaRepository<PostCollection, Long> {

    /**
     * 检查是否已收藏
     */
    Optional<PostCollection> findByUserIdAndPostId(Long userId, Long postId);

    /**
     * 检查是否已收藏
     */
    boolean existsByUserIdAndPostId(Long userId, Long postId);

    /**
     * 删除收藏
     */
    void deleteByUserIdAndPostId(Long userId, Long postId);

    /**
     * 查询用户的收藏列表
     */
    Page<PostCollection> findByUserIdOrderByCreatedAtDesc(Long userId, Pageable pageable);

    /**
     * 批量检查收藏状态
     */
    List<PostCollection> findByUserIdAndPostIdIn(Long userId, List<Long> postIds);

    /**
     * 统计用户收藏数
     */
    long countByUserId(Long userId);
}
