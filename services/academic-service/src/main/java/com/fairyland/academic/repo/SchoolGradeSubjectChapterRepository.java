package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolGradeSubjectChapter;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolGradeSubjectChapterRepository extends JpaRepository<SchoolGradeSubjectChapter, UUID> {
  List<SchoolGradeSubjectChapter> findBySubjectIdOrderBySortOrderAsc(UUID subjectId);

  void deleteBySubjectId(UUID subjectId);
}