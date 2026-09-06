package com.gamelive.repository;

import com.gamelive.entity.LiveHistory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface LiveHistoryRepository extends JpaRepository<LiveHistory, Long> {

    /**
     * 统计用户直播场次
     */
    long countByUserId(String userId);

    /**
     * 按用户查询直播历史
     */
    @Query("SELECT l FROM LiveHistory l WHERE l.userId = :userId ORDER BY l.startedAt DESC")
    List<LiveHistory> findByUserIdOrderByStartedAtDesc(@Param("userId") String userId, int page, int size);

    /**
     * 按用户分页查询直播历史
     */
    Page<LiveHistory> findByUserIdOrderByStartedAtDesc(String userId, Pageable pageable);
}
