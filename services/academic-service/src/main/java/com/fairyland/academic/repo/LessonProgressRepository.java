package com.fairyland.academic.repo;

import com.fairyland.academic.domain.LessonProgress;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LessonProgressRepository extends JpaRepository<LessonProgress, UUID> {
  Optional<LessonProgress> findByLessonIdAndStudentId(UUID lessonId, UUID studentId);

  List<LessonProgress> findByCourseIdAndStudentId(UUID courseId, UUID studentId);

  long countByCourseIdAndStudentIdAndCompletedTrue(UUID courseId, UUID studentId);

  long countByCourseIdAndCompletedTrue(UUID courseId);
}
