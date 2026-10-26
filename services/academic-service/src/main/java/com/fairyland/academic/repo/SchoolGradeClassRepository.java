package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolGradeClass;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolGradeClassRepository extends JpaRepository<SchoolGradeClass, UUID> {
  List<SchoolGradeClass> findByAcademicYearOrderByNameAsc(String academicYear);

  List<SchoolGradeClass> findAllByOrderByAcademicYearDescNameAsc();

  Optional<SchoolGradeClass> findByAcademicYearAndCode(String academicYear, String code);

  long countByStatus(String status);
}
