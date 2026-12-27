package com.fairyland.academic.repo;

import com.fairyland.academic.domain.Subject;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SubjectRepository extends JpaRepository<Subject, UUID> {
  List<Subject> findByCourseIdOrderBySortOrderAsc(UUID courseId);

  List<Subject> findByCourseIdAndActiveTrueOrderBySortOrderAsc(UUID courseId);

  boolean existsByCourseIdAndTitleIgnoreCase(UUID courseId, String title);

  boolean existsByCourseIdAndTitleIgnoreCaseAndIdNot(UUID courseId, String title, UUID id);

  void deleteByCourseId(UUID courseId);
}
