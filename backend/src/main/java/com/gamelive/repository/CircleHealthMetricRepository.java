package com.gamelive.repository;

import com.gamelive.entity.CircleHealthMetric;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.Optional;

@Repository
public interface CircleHealthMetricRepository extends JpaRepository<CircleHealthMetric, Long> {

    Optional<CircleHealthMetric> findByCircleIdAndMetricDate(String circleId, LocalDate metricDate);

    void deleteByCircleId(String circleId);
}
