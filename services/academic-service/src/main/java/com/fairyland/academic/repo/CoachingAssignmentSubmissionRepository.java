package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CoachingAssignmentSubmission;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoachingAssignmentSubmissionRepository extends JpaRepository<CoachingAssignmentSubmission, UUID> {
  List<CoachingAssignmentSubmission> findByAssignmentIdOrderByCreatedAtAsc(UUID assignmentId);

  List<CoachingAssignmentSubmission> findByAssignmentIdIn(Collection<UUID> assignmentIds);

  Optional<CoachingAssignmentSubmission> findByAssignmentIdAndStudentUserId(UUID assignmentId, UUID studentUserId);

  List<CoachingAssignmentSubmission> findByStudentUserIdOrderByCreatedAtDesc(UUID studentUserId);

  List<CoachingAssignmentSubmission> findByStatusOrderBySubmittedAtDesc(String status);

  List<CoachingAssignmentSubmission> findAllByOrderByCreatedAtDesc();
}
