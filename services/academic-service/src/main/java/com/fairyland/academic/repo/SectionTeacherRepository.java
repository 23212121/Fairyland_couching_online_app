package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SectionTeacher;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SectionTeacherRepository extends JpaRepository<SectionTeacher, UUID> {
  List<SectionTeacher> findBySectionId(UUID sectionId);

  List<SectionTeacher> findByTeacherId(UUID teacherId);

  void deleteBySectionId(UUID sectionId);
}