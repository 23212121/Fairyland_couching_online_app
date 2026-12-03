package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolExtraClass;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolExtraClassRepository extends JpaRepository<SchoolExtraClass, UUID> {
  List<SchoolExtraClass> findByClassIdOrderBySessionDateDescStartTimeAsc(UUID classId);

  List<SchoolExtraClass> findAllByOrderBySessionDateDescStartTimeAsc();

  List<SchoolExtraClass> findByTeacherIdAndSessionDate(UUID teacherId, LocalDate sessionDate);

  List<SchoolExtraClass> findByTeacherIdOrderBySessionDateDescStartTimeAsc(UUID teacherId);

  long countBySubjectId(UUID subjectId);
}
