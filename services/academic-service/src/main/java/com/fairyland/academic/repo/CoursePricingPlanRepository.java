package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CoursePricingPlan;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoursePricingPlanRepository extends JpaRepository<CoursePricingPlan, UUID> {
  List<CoursePricingPlan> findByCourseIdOrderByValidityDaysAsc(UUID courseId);

  void deleteByCourseId(UUID courseId);
}
