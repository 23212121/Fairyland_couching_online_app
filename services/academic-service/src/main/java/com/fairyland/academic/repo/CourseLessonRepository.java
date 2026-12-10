package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CourseLesson;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CourseLessonRepository extends JpaRepository<CourseLesson, UUID> {
  List<CourseLesson> findByCourseIdOrderBySequenceNoAsc(UUID courseId);

  List<CourseLesson> findByChapterIdOrderBySequenceNoAsc(UUID chapterId);

  long countByCourseId(UUID courseId);

  long countByCourseIdAndStatus(UUID courseId, String status);

  void deleteByCourseId(UUID courseId);

  void deleteByChapterId(UUID chapterId);
}
