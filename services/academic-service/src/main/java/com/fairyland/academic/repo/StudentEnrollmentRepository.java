package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentEnrollment;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentEnrollmentRepository extends JpaRepository<StudentEnrollment, UUID> {
  Optional<StudentEnrollment> findByStudentId(UUID studentId);

  List<StudentEnrollment> findByStudentIdIn(Collection<UUID> studentIds);
}
