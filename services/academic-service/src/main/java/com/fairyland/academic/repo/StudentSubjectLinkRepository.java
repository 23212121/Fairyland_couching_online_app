package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentSubjectLink;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentSubjectLinkRepository extends JpaRepository<StudentSubjectLink, UUID> {
  List<StudentSubjectLink> findByStudentUserIdAndStatusOrderByAssignedAtDesc(UUID studentUserId, String status);

  boolean existsByStudentUserIdAndSubjectId(UUID studentUserId, UUID subjectId);

  boolean existsByStudentUserIdAndSubjectIdAndStatus(UUID studentUserId, UUID subjectId, String status);
}