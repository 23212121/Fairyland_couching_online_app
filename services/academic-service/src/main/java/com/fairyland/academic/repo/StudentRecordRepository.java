package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentRecord;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentRecordRepository extends JpaRepository<StudentRecord, UUID> {
  List<StudentRecord> findAllByOrderByCreatedAtDesc();

  boolean existsByUsername(String username);
}
