package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolStudentNotice;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolStudentNoticeRepository extends JpaRepository<SchoolStudentNotice, UUID> {
  List<SchoolStudentNotice> findByStudentUserIdAndArchivedFalseOrderByCreatedAtDesc(UUID studentUserId);

  long countByStudentUserIdAndReadFalseAndArchivedFalse(UUID studentUserId);

  Optional<SchoolStudentNotice> findByIdAndStudentUserId(UUID id, UUID studentUserId);

  Optional<SchoolStudentNotice> findByStudentUserIdAndCategoryAndReferenceId(
      UUID studentUserId, String category, String referenceId);

  List<SchoolStudentNotice> findByStudentUserIdAndReadFalseAndArchivedFalse(UUID studentUserId);
}
