package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolHomeworkSubmission;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolHomeworkSubmissionRepository extends JpaRepository<SchoolHomeworkSubmission, UUID> {
  List<SchoolHomeworkSubmission> findByHomeworkIdOrderByCreatedAtAsc(UUID homeworkId);

  Optional<SchoolHomeworkSubmission> findByHomeworkIdAndStudentUserId(UUID homeworkId, UUID studentUserId);

  List<SchoolHomeworkSubmission> findByStudentUserIdOrderByCreatedAtDesc(UUID studentUserId);

  long countByHomeworkIdAndStatus(UUID homeworkId, String status);
}
