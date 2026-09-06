package com.gamelive.repository;

import com.gamelive.entity.CircleFlowEvent;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface CircleFlowEventRepository extends JpaRepository<CircleFlowEvent, Long> {

    List<CircleFlowEvent> findBySourceCircleIdOrderByEventTimeDesc(String sourceCircleId);

    List<CircleFlowEvent> findByTargetCircleIdOrderByEventTimeDesc(String targetCircleId);
}
