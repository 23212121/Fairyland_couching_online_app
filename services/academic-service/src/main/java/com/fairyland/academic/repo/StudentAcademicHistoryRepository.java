package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentAcademicHistory;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentAcademicHistoryRepository extends JpaRepository<StudentAcademicHistory, UUID> {
  List<StudentAcademicHistory> findTop50ByRecordIdOrderByCreatedAtDesc(UUID recordId);
}
