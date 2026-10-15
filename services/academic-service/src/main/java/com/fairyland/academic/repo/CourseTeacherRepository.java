package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CourseTeacher;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CourseTeacherRepository extends JpaRepository<CourseTeacher, UUID> {
  List<CourseTeacher> findByCourseId(UUID courseId);

  List<CourseTeacher> findByTeacherId(UUID teacherId);

  boolean existsByCourseIdAndTeacherId(UUID courseId, UUID teacherId);

  boolean existsByCourseIdAndTeacherIdAndSubjectId(UUID courseId, UUID teacherId, UUID subjectId);

  boolean existsByCourseIdAndTeacherIdAndSubjectIdIsNull(UUID courseId, UUID teacherId);

  void deleteByCourseIdAndTeacherIdAndSubjectId(UUID courseId, UUID teacherId, UUID subjectId);

  void deleteByCourseIdAndTeacherIdAndSubjectIdIsNull(UUID courseId, UUID teacherId);

  void deleteByCourseId(UUID courseId);

  void deleteBySubjectId(UUID subjectId);
}
