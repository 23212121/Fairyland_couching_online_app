package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LearningAssignmentTeacher;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LearningAssignmentTeacherRepository extends JpaRepository<LearningAssignmentTeacher, UUID> {
  List<LearningAssignmentTeacher> findByAssignmentId(UUID assignmentId);

  void deleteByAssignmentId(UUID assignmentId);
}