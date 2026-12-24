package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CoachingAssignmentAttachment;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoachingAssignmentAttachmentRepository extends JpaRepository<CoachingAssignmentAttachment, UUID> {
  Optional<CoachingAssignmentAttachment> findByAssignmentIdAndKind(UUID assignmentId, String kind);

  Optional<CoachingAssignmentAttachment> findBySubmissionIdAndKind(UUID submissionId, String kind);
}