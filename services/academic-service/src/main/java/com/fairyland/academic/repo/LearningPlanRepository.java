package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LearningPlan;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LearningPlanRepository extends JpaRepository<LearningPlan, UUID> {
  List<LearningPlan> findAllByOrderByUpdatedAtDesc();
}