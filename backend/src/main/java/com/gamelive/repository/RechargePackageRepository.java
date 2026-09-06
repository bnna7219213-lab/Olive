package com.gamelive.repository;

import com.gamelive.entity.RechargePackage;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface RechargePackageRepository extends JpaRepository<RechargePackage, Long> {

    Optional<RechargePackage> findByPackageId(String packageId);

    List<RechargePackage> findByStatusOrderBySortOrder(RechargePackage.PackageStatus status);

    List<RechargePackage> findByIsDefaultTrue();
}
