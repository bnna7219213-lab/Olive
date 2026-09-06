package com.gamelive.repository;

import com.gamelive.entity.Gift;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface GiftRepository extends JpaRepository<Gift, Long> {

    Optional<Gift> findByGiftId(String giftId);

    List<Gift> findByIsActiveTrueOrderBySortOrder();

    List<Gift> findByType(Gift.GiftType type);
}
