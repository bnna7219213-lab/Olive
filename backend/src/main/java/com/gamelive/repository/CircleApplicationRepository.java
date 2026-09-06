package com.gamelive.repository;

import com.gamelive.entity.CircleApplication;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface CircleApplicationRepository extends JpaRepository<CircleApplication, Long> {

    Optional<CircleApplication> findByApplicationId(String applicationId);

    Page<CircleApplication> findByCircleIdAndStatus(
        String circleId, CircleApplication.ApplicationStatus status, Pageable pageable);

    boolean existsByCircleIdAndApplicantIdAndStatus(
        String circleId, Long applicantId, CircleApplication.ApplicationStatus status);

    List<CircleApplication> findByApplicantId(Long applicantId);
}
