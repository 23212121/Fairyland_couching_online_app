package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CourseChapter;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CourseChapterRepository extends JpaRepository<CourseChapter, UUID> {
  List<CourseChapter> findByCourseIdOrderBySortOrderAsc(UUID courseId);

  List<CourseChapter> findBySubjectIdOrderBySortOrderAsc(UUID subjectId);

  long countByCourseId(UUID courseId);

  void deleteByCourseId(UUID courseId);
}
