package com.fairyland.academic.repo;

import com.fairyland.academic.domain.TeacherSubject;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TeacherSubjectRepository extends JpaRepository<TeacherSubject, UUID> {
  List<TeacherSubject> findByTeacherIdOrderBySubjectNameAsc(UUID teacherId);
}
