package com.fairyland.assessment.repo;

import com.fairyland.assessment.domain.Attempt;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AttemptRepository extends JpaRepository<Attempt, UUID> {
  Optional<Attempt> findByQuizIdAndStudentId(UUID quizId, UUID studentId);

  List<Attempt> findByQuizIdAndSubmittedAtIsNotNullOrderBySubmittedAtDesc(UUID quizId);
}
