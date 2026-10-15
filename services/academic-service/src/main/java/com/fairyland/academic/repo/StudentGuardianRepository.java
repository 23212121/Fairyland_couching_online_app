package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentGuardian;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentGuardianRepository extends JpaRepository<StudentGuardian, UUID> {
  Optional<StudentGuardian> findByStudentId(UUID studentId);
}
