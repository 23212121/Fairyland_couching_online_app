package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentAcademicRecord;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentAcademicRecordRepository extends JpaRepository<StudentAcademicRecord, UUID> {
  List<StudentAcademicRecord> findByTeacherIdOrderByClassNameAscSubjectNameAsc(UUID teacherId);

  Optional<StudentAcademicRecord> findByStudentUserIdAndTeacherIdAndSubjectName(
      UUID studentUserId, UUID teacherId, String subjectName);

  Optional<StudentAcademicRecord> findByStudentUserIdAndTeacherIdAndSubjectId(
      UUID studentUserId, UUID teacherId, UUID subjectId);

  List<StudentAcademicRecord> findByStudentUserIdOrderByUpdatedAtDesc(UUID studentUserId);
}
