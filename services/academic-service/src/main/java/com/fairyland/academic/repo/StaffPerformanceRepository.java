package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StaffPerformance;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StaffPerformanceRepository extends JpaRepository<StaffPerformance, UUID> {
  List<StaffPerformance> findByPersonIdOrderByCreatedAtDesc(UUID personId);
}
