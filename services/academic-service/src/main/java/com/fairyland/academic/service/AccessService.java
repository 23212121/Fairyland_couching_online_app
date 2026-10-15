package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class AccessService {
  private final CourseRepository courses;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;

  @Autowired
  public AccessService(CourseRepository courses, CourseTeacherRepository teachers, EnrollmentRepository enrollments) {
    this.courses = courses;
    this.teachers = teachers;
    this.enrollments = enrollments;
  }

  public Course requireCourse(UUID id) {
    return courses.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Course not found"));
  }

  public AccessInfo describe(UUID courseId, UUID userId, Role role) {
    Course course = requireCourse(courseId);
    return new AccessInfo(state(course, userId, role), course.getTitle(), course.getStartAt(), course.getEndAt());
  }

  public AccessState stateFor(AuthenticatedUser user, Course course) {
    return state(course, user.id(), user.role());
  }

  public void requireManager(AuthenticatedUser user, UUID courseId) {
    if (user.role().isAdmin()) {
      return;
    }
    if (user.role() == Role.TEACHER && teachers.existsByCourseIdAndTeacherId(courseId, user.id())) {
      return;
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this course");
  }

  public void requireActiveStudent(AuthenticatedUser user, Course course) {
    AccessState state = state(course, user.id(), user.role());
    if (user.role().isAdmin() || (user.role() == Role.TEACHER && state == AccessState.ACTIVE)) {
      return;
    }
    if (state == AccessState.ACTIVE) {
      return;
    }
    throw new ApiException(HttpStatus.FORBIDDEN, message(state));
  }

  public static String message(AccessState state) {
    return switch (state) {
      case NOT_ENROLLED -> "Buy this course to open it";
      case NOT_STARTED -> "This course has not started yet";
      case ENDED -> "This course has ended";
      case NOT_ASSIGNED -> "You are not assigned to this course";
      case ACTIVE -> "Allowed";
    };
  }

  private AccessState state(Course course, UUID userId, Role role) {
    if (role.isAdmin()) {
      return AccessState.ACTIVE;
    }
    if (role == Role.TEACHER) {
      return teachers.existsByCourseIdAndTeacherId(course.getId(), userId)
          ? AccessState.ACTIVE
          : AccessState.NOT_ASSIGNED;
    }
    if (!enrollments.existsByCourseIdAndStudentId(course.getId(), userId)) {
      return AccessState.NOT_ENROLLED;
    }
    Instant now = Instant.now();
    if (now.isBefore(course.getStartAt())) {
      return AccessState.NOT_STARTED;
    }
    if (now.isAfter(course.getEndAt())) {
      return AccessState.ENDED;
    }
    return AccessState.ACTIVE;
  }
}
