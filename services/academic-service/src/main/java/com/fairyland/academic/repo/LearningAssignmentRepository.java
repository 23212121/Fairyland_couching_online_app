package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LearningAssignment;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LearningAssignmentRepository extends JpaRepository<LearningAssignment, UUID> {
  List<LearningAssignment> findBySectionIdAndStatus(UUID sectionId, String status);

  List<LearningAssignment> findAllByOrderByUpdatedAtDesc();
}