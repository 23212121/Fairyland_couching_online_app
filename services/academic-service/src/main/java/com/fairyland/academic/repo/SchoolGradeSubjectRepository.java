package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolGradeSubject;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolGradeSubjectRepository extends JpaRepository<SchoolGradeSubject, UUID> {
  List<SchoolGradeSubject> findByClassIdOrderBySubjectNameAsc(UUID classId);

  List<SchoolGradeSubject> findByDefaultTeacherId(UUID defaultTeacherId);

  long countByClassId(UUID classId);

  Optional<SchoolGradeSubject> findByClassIdAndSubjectNameIgnoreCase(UUID classId, String subjectName);

  List<SchoolGradeSubject> findBySubjectCodeIgnoreCase(String subjectCode);

  Optional<SchoolGradeSubject> findByPublicIdIgnoreCase(String publicId);
}
