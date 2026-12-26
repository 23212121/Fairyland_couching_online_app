package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LearningPlanItem;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LearningPlanItemRepository extends JpaRepository<LearningPlanItem, UUID> {
  List<LearningPlanItem> findByPlanIdOrderBySequenceNoAsc(UUID planId);

  void deleteByPlanId(UUID planId);
}