package com.fairyland.academic.service;

import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.ChatPerson;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import java.io.InputStream;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class TeacherChatRosterService {
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final CourseRepository courses;
  private final StudentRecordRepository students;
  private final IdentityClient identity;
  private final AccessService access;
  private final ObjectStorage storage;

  public TeacherChatRosterService(
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      CourseRepository courses,
      StudentRecordRepository students,
      IdentityClient identity,
      AccessService access,
      ObjectStorage storage) {
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.courses = courses;
    this.students = students;
    this.identity = identity;
    this.access = access;
    this.storage = storage;
  }

  public record Photo(String contentType, InputStream stream) {}

  public List<ChatPerson> studentsForTeacher(UUID teacherId) {
    Set<UUID> ids = new LinkedHashSet<>();
    Instant now = Instant.now();
    for (CourseTeacher link : teachers.findByTeacherId(teacherId)) {
      Course course = courses.findById(link.getCourseId()).orElse(null);
      if (course == null) {
        continue;
      }
      for (Enrollment enrollment : enrollments.findByCourseId(course.getId())) {
        if (AccessService.grantsContent(enrollment) || (course.isFree() && course.isPublished() && access.enrollmentActive(course, enrollment, now))) {
          ids.add(enrollment.getStudentId());
        }
      }
    }
    return people(ids);
  }

  public List<ChatPerson> teachersForStudent(UUID studentId) {
    Set<UUID> ids = new LinkedHashSet<>();
    for (Enrollment enrollment : enrollments.findByStudentId(studentId)) {
      if (!AccessService.grantsContent(enrollment)) {
        continue;
      }
      for (CourseTeacher link : teachers.findByCourseId(enrollment.getCourseId())) {
        ids.add(link.getTeacherId());
      }
    }
    return people(ids);
  }

  public boolean allowed(UUID teacherId, UUID studentId) {
    if (teacherId == null || studentId == null) {
      return false;
    }
    for (Enrollment enrollment : enrollments.findByStudentId(studentId)) {
      if (!AccessService.grantsContent(enrollment)) {
        continue;
      }
      if (teachers.existsByCourseIdAndTeacherId(enrollment.getCourseId(), teacherId)) {
        return true;
      }
    }
    return false;
  }

  public Photo photo(AuthenticatedUser user, UUID targetUserId) {
    if (user.role() == Role.STUDENT) {
      if (!user.id().equals(targetUserId) && !allowed(targetUserId, user.id())) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You can only open photos for your assigned teachers");
      }
    } else if (user.role() == Role.TEACHER) {
      if (!user.id().equals(targetUserId) && !allowed(user.id(), targetUserId)) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You can only open photos for students in your assigned classes");
      }
    } else if (!user.role().isAdmin()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot open this photo");
    }
    StudentRecord student = students.findByUserId(targetUserId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "No photo"));
    if (student.getPhotoKey() == null || student.getPhotoKey().isBlank()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "No photo");
    }
    String type = student.getPhotoContentType() == null || student.getPhotoContentType().isBlank()
        ? "image/jpeg"
        : student.getPhotoContentType();
    return new Photo(type, storage.get(student.getPhotoKey()));
  }

  private List<ChatPerson> people(Set<UUID> ids) {
    if (ids.isEmpty()) {
      return List.of();
    }
    Map<UUID, UserInfo> users = new LinkedHashMap<>();
    try {
      for (UserInfo user : identity.lookup(new ArrayList<>(ids))) {
        users.put(user.id(), user);
      }
    } catch (RuntimeException ignored) {
    }
    List<ChatPerson> rows = new ArrayList<>();
    for (UUID id : ids) {
      UserInfo user = users.get(id);
      StudentRecord record = students.findByUserId(id).orElse(null);
      String name = user != null && user.fullName() != null && !user.fullName().isBlank()
          ? user.fullName()
          : record != null ? record.getFullName() : "Member";
      boolean hasPhoto = record != null && record.getPhotoKey() != null && !record.getPhotoKey().isBlank();
      rows.add(new ChatPerson(id, name, hasPhoto));
    }
    rows.sort(Comparator.comparing(ChatPerson::fullName, String.CASE_INSENSITIVE_ORDER));
    return rows;
  }
}
