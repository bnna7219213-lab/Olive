package com.gamelive.repository;

import com.gamelive.entity.Circle;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.Set;

@Repository
public interface CircleRepository extends JpaRepository<Circle, Long> {

    Optional<Circle> findByCircleIdAndIsActiveTrue(String circleId);

    List<Circle> findByOwnerIdAndIsActiveTrue(Long ownerId);

    @Query("SELECT c FROM Circle c WHERE c.isActive = true AND LOWER(c.name) LIKE LOWER(CONCAT('%', :kw, '%'))")
    Page<Circle> searchByName(@Param("kw") String keyword, Pageable pageable);

    @Query(value = "SELECT c.* FROM circles c " +
        "JOIN circle_tags ct ON c.circle_id = ct.circle_id " +
        "WHERE ct.tag IN (:tags) AND c.is_active = 1 " +
        "GROUP BY c.id ORDER BY COUNT(ct.tag) DESC LIMIT :limit",
        nativeQuery = true)
    List<Circle> findHealthiestByTags(@Param("tags") String[] tags,
                                      @Param("limit") int limit);

    @Query(value = "SELECT DISTINCT cm2.user_id FROM circle_members cm1 " +
        "JOIN circle_members cm2 ON cm1.circle_id = cm2.circle_id " +
        "WHERE cm1.user_id = :userId AND cm2.user_id != :userId AND cm1.is_active = 1 AND cm2.is_active = 1 " +
        "LIMIT :limit",
        nativeQuery = true)
    Set<Long> findFriendUserIds(@Param("userId") Long userId, @Param("limit") int limit);

    List<Circle> findByIsActiveTrue();

    @Query(value = "SELECT DISTINCT uit.user_id FROM user_interest_tags uit " +
        "WHERE uit.tag IN (:tags) " +
        "AND uit.user_id NOT IN (" +
        "  SELECT cm.user_id FROM circle_members cm " +
        "  WHERE cm.circle_id = :circleId AND cm.is_active = 1" +
        ") LIMIT :limit",
        nativeQuery = true)
    List<Long> findUsersByTagsNotInCircle(@Param("tags") String[] tags,
                                          @Param("circleId") String circleId,
                                          @Param("limit") int limit);
}
