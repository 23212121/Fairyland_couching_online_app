package com.fairyland.assessment.repo;

import com.fairyland.assessment.domain.AttemptStatus;
import com.fairyland.assessment.domain.StudentTest;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentTestRepository extends JpaRepository<StudentTest, UUID> {
  List<StudentTest> findByTestIdAndStudentIdOrderByAttemptNumberDesc(UUID testId, UUID studentId);

  List<StudentTest> findByTestIdOrderBySubmittedAtDesc(UUID testId);

  long countByTestId(UUID testId);

  Optional<StudentTest> findFirstByTestIdAndStudentIdAndStatusOrderByAttemptNumberDesc(UUID testId, UUID studentId, AttemptStatus status);

  boolean existsByTestIdAndStatusNot(UUID testId, AttemptStatus status);
}
