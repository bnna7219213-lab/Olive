package com.gamelive.repository;

import com.gamelive.entity.Follow;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

@Repository
public interface FollowRepository extends JpaRepository<Follow, Long> {

    /**
     * 检查是否已关注
     */
    boolean existsByFollowerIdAndFollowingId(String followerId, String followingId);

    /**
     * 统计粉丝数
     */
    long countByFollowingId(String followingId);

    /**
     * 统计关注数
     */
    long countByFollowerId(String followerId);

    /**
     * 删除关注关系
     */
    void deleteByFollowerIdAndFollowingId(String followerId, String followingId);
}
