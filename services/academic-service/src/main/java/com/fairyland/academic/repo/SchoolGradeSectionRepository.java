package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolGradeSection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolGradeSectionRepository extends JpaRepository<SchoolGradeSection, UUID> {
  List<SchoolGradeSection> findByClassIdOrderByNameAsc(UUID classId);

  List<SchoolGradeSection> findByClassTeacherId(UUID classTeacherId);

  long countByClassId(UUID classId);
}
