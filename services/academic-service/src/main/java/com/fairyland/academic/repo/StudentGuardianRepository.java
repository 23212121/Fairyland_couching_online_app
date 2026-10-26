package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentGuardian;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentGuardianRepository extends JpaRepository<StudentGuardian, UUID> {
  Optional<StudentGuardian> findByStudentId(UUID studentId);

  List<StudentGuardian> findByStudentIdIn(Collection<UUID> studentIds);
}
