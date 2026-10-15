package com.fairyland.assessment.repo;

import com.fairyland.assessment.domain.StudentAnswer;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentAnswerRepository extends JpaRepository<StudentAnswer, UUID> {}
