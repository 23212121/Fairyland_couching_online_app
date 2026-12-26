package com.fairyland.assessment.repo;

import com.fairyland.assessment.domain.Quiz;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface QuizRepository extends JpaRepository<Quiz, UUID> {
  List<Quiz> findBySubjectIdOrderByOpenAtAsc(UUID subjectId);

  List<Quiz> findAllByOrderByOpenAtAsc();
}
