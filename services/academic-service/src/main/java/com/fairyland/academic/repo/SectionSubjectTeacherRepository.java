package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SectionSubjectTeacher;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SectionSubjectTeacherRepository extends JpaRepository<SectionSubjectTeacher, UUID> {
  List<SectionSubjectTeacher> findBySectionId(UUID sectionId);

  List<SectionSubjectTeacher> findByTeacherId(UUID teacherId);

  List<SectionSubjectTeacher> findBySubjectId(UUID subjectId);

  void deleteBySubjectId(UUID subjectId);
}
