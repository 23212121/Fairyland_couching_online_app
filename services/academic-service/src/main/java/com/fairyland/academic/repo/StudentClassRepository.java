package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentClassRecord;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentClassRepository extends JpaRepository<StudentClassRecord, UUID> {
  Optional<StudentClassRecord> findByStudentId(UUID studentId);
}
