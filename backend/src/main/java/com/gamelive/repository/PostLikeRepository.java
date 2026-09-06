package com.gamelive.repository;

import com.gamelive.entity.PostLike;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 帖子/评论点赞Repository
 */
@Repository
public interface PostLikeRepository extends JpaRepository<PostLike, Long> {

    /**
     * 检查用户是否已点赞
     */
    Optional<PostLike> findByUserIdAndTargetIdAndTargetType(
            Long userId, Long targetId, PostLike.LikeTargetType targetType);

    /**
     * 检查是否已点赞
     */
    boolean existsByUserIdAndTargetIdAndTargetType(
            Long userId, Long targetId, PostLike.LikeTargetType targetType);

    /**
     * 删除点赞记录
     */
    void deleteByUserIdAndTargetIdAndTargetType(
            Long userId, Long targetId, PostLike.LikeTargetType targetType);

    /**
     * 批量检查点赞状态
     */
    List<PostLike> findByUserIdAndTargetIdInAndTargetType(
            Long userId, List<Long> targetIds, PostLike.LikeTargetType targetType);
}
