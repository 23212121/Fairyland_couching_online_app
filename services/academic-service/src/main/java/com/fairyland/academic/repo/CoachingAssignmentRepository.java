package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CoachingAssignment;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoachingAssignmentRepository extends JpaRepository<CoachingAssignment, UUID> {
  List<CoachingAssignment> findByTeacherIdOrderByDueAtAsc(UUID teacherId);

  List<CoachingAssignment> findByCreatedByOrderByCreatedAtDesc(UUID createdBy);

  List<CoachingAssignment> findBySectionIdInOrderByDueAtAsc(Collection<UUID> sectionIds);

  List<CoachingAssignment> findByCourseIdInOrderByDueAtAsc(Collection<UUID> courseIds);

  List<CoachingAssignment> findByCourseIdOrderByDueAtAsc(UUID courseId);

  List<CoachingAssignment> findByClassIdInOrderByDueAtAsc(Collection<UUID> classIds);

  List<CoachingAssignment> findAllByOrderByCreatedAtDesc();
}
