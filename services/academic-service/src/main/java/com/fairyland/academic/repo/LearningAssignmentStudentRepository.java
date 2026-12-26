package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LearningAssignmentStudent;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LearningAssignmentStudentRepository extends JpaRepository<LearningAssignmentStudent, UUID> {
  List<LearningAssignmentStudent> findByStudentUserId(UUID studentUserId);

  List<LearningAssignmentStudent> findByAssignmentId(UUID assignmentId);

  void deleteByAssignmentId(UUID assignmentId);
}