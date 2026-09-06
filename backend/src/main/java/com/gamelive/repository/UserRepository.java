package com.gamelive.repository;

import com.gamelive.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface UserRepository extends JpaRepository<User, Long> {

    Optional<User> findByUsername(String username);

    Optional<User> findByEmail(String email);

    boolean existsByUsername(String username);

    boolean existsByEmail(String email);

    @Modifying
    @Query("UPDATE User u SET u.coins = u.coins + :amount WHERE u.id = :userId AND u.coins + :amount >= 0")
    int updateCoins(@Param("userId") Long userId, @Param("amount") Long amount);

    @Modifying
    @Query("UPDATE User u SET u.diamonds = u.diamonds + :amount WHERE u.id = :userId")
    int updateDiamonds(@Param("userId") Long userId, @Param("amount") Long amount);

    @Modifying
    @Query("UPDATE User u SET u.earnedGiftValue = u.earnedGiftValue + :value WHERE u.id = :userId")
    int updateEarnedGiftValue(@Param("userId") Long userId, @Param("value") Long value);

    @Modifying
    @Query("UPDATE User u SET u.totalGiftValue = u.totalGiftValue + :value WHERE u.id = :userId")
    int updateTotalGiftValue(@Param("userId") Long userId, @Param("value") Long value);

    @Modifying
    @Query("UPDATE User u SET u.experience = u.experience + :exp, u.level = :newLevel WHERE u.id = :userId")
    int updateExperience(@Param("userId") Long userId, @Param("exp") Integer exp, @Param("newLevel") Integer level);
}
