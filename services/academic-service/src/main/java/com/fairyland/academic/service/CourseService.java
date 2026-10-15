package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.AssignTeacherRequest;
import com.fairyland.academic.dto.AcademicDtos.CourseDetail;
import com.fairyland.academic.dto.AcademicDtos.CourseSummary;
import com.fairyland.academic.dto.AcademicDtos.SubjectResponse;
import com.fairyland.academic.dto.AcademicDtos.TeacherAssignmentResponse;
import com.fairyland.academic.dto.AcademicDtos.UpsertCourseRequest;
import com.fairyland.academic.dto.AcademicDtos.UpsertSubjectRequest;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.MaterialRepository;
import com.fairyland.academic.repo.SubjectRepository;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CourseService {
  private final CourseRepository courses;
  private final SubjectRepository subjects;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final MaterialRepository materials;
  private final AccessService access;
  private final IdentityClient identity;

  @Autowired
  public CourseService(
      CourseRepository courses,
      SubjectRepository subjects,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      MaterialRepository materials,
      AccessService access,
      IdentityClient identity) {
    this.courses = courses;
    this.subjects = subjects;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.materials = materials;
    this.access = access;
    this.identity = identity;
  }

  public List<CourseSummary> list(AuthenticatedUser user) {
    List<Course> found;
    if (user.role().isAdmin()) {
      found = courses.findAllByOrderByCreatedAtDesc();
    } else if (user.role() == Role.TEACHER) {
      found = loadAssigned(user.id());
    } else {
      found = courses.findByPublishedTrueOrderByStartAtAsc();
    }
    return found.stream().map(course -> summary(user, course)).toList();
  }

  public List<CourseSummary> mine(AuthenticatedUser user) {
    if (user.role().isAdmin()) {
      return list(user);
    }
    if (user.role() == Role.TEACHER) {
      return loadAssigned(user.id()).stream().map(course -> summary(user, course)).toList();
    }
    List<UUID> ids = enrollments.findByStudentId(user.id()).stream().map(item -> item.getCourseId()).toList();
    if (ids.isEmpty()) {
      return List.of();
    }
    return courses.findByIdIn(ids).stream()
        .sorted(Comparator.comparing(Course::getStartAt))
        .map(course -> summary(user, course))
        .toList();
  }

  public CourseDetail get(AuthenticatedUser user, UUID id) {
    Course course = access.requireCourse(id);
    AccessState state = access.stateFor(user, course);
    if (user.role() == Role.STUDENT && !course.isPublished() && !state.enrolled()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Course not found");
    }
    if (user.role() == Role.TEACHER && state == AccessState.NOT_ASSIGNED && !course.isPublished()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Course not found");
    }
    return detail(user, course);
  }

  @Transactional
  public CourseDetail create(AuthenticatedUser user, UpsertCourseRequest request) {
    AccessGuard.requireAdmin(user);
    Course course = new Course();
    apply(course, request);
    course.setCreatedBy(user.id());
    courses.save(course);
    return detail(user, course);
  }

  @Transactional
  public CourseDetail update(AuthenticatedUser user, UUID id, UpsertCourseRequest request) {
    AccessGuard.requireAdmin(user);
    Course course = access.requireCourse(id);
    apply(course, request);
    return detail(user, courses.save(course));
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    if (enrollments.countByCourseId(id) > 0) {
      throw new ApiException(HttpStatus.CONFLICT, "Unpublish a course that already has students");
    }
    materials.deleteByCourseId(id);
    teachers.deleteByCourseId(id);
    subjects.deleteByCourseId(id);
    courses.deleteById(id);
  }

  @Transactional
  public SubjectResponse addSubject(AuthenticatedUser user, UUID courseId, UpsertSubjectRequest request) {
    access.requireManager(user, courseId);
    access.requireCourse(courseId);
    Subject subject = new Subject();
    subject.setCourseId(courseId);
    subject.setTitle(request.title().trim());
    subject.setDescription(clean(request.description()));
    subject.setSortOrder(subjects.findByCourseIdOrderBySortOrderAsc(courseId).size());
    subjects.save(subject);
    return subjectResponse(subject, false, List.of());
  }

  @Transactional
  public SubjectResponse updateSubject(AuthenticatedUser user, UUID subjectId, UpsertSubjectRequest request) {
    Subject subject = requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    subject.setTitle(request.title().trim());
    subject.setDescription(clean(request.description()));
    return subjectResponse(subjects.save(subject), false, List.of());
  }

  @Transactional
  public void deleteSubject(AuthenticatedUser user, UUID subjectId) {
    Subject subject = requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    materials.deleteBySubjectId(subjectId);
    teachers.deleteBySubjectId(subjectId);
    subjects.delete(subject);
  }

  public Subject requireSubject(UUID id) {
    return subjects.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
  }

  public SubjectResponse subject(AuthenticatedUser user, UUID id) {
    Subject subject = requireSubject(id);
    Course course = access.requireCourse(subject.getCourseId());
    AccessState state = access.stateFor(user, course);
    boolean locked = user.role() == Role.STUDENT && state != AccessState.ACTIVE;
    if (user.role() == Role.STUDENT && !state.enrolled() && !course.isPublished()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Subject not found");
    }
    if (user.role() == Role.TEACHER && state != AccessState.ACTIVE) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this course");
    }
    return subjectResponse(subject, locked, List.of());
  }

  @Transactional
  public TeacherAssignmentResponse assign(AuthenticatedUser user, UUID courseId, AssignTeacherRequest request) {
    AccessGuard.requireAdmin(user);
    access.requireCourse(courseId);
    if (request.subjectId() != null) {
      Subject subject = requireSubject(request.subjectId());
      if (!subject.getCourseId().equals(courseId)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That subject is not in this course");
      }
    }
    UserInfo teacher = identity.user(request.teacherId());
    if (teacher.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a teacher account");
    }
    boolean exists = request.subjectId() == null
        ? teachers.existsByCourseIdAndTeacherIdAndSubjectIdIsNull(courseId, request.teacherId())
        : teachers.existsByCourseIdAndTeacherIdAndSubjectId(courseId, request.teacherId(), request.subjectId());
    if (exists) {
      throw new ApiException(HttpStatus.CONFLICT, "That teacher is already assigned");
    }
    CourseTeacher row = new CourseTeacher();
    row.setCourseId(courseId);
    row.setTeacherId(request.teacherId());
    row.setSubjectId(request.subjectId());
    teachers.save(row);
    return new TeacherAssignmentResponse(row.getId(), row.getTeacherId(), row.getSubjectId());
  }

  @Transactional
  public void unassign(AuthenticatedUser user, UUID courseId, UUID teacherId, UUID subjectId) {
    AccessGuard.requireAdmin(user);
    if (subjectId == null) {
      teachers.deleteByCourseIdAndTeacherIdAndSubjectIdIsNull(courseId, teacherId);
    } else {
      teachers.deleteByCourseIdAndTeacherIdAndSubjectId(courseId, teacherId, subjectId);
    }
  }

  private List<Course> loadAssigned(UUID teacherId) {
    LinkedHashSet<UUID> ids = new LinkedHashSet<>();
    teachers.findByTeacherId(teacherId).forEach(row -> ids.add(row.getCourseId()));
    if (ids.isEmpty()) {
      return List.of();
    }
    return courses.findByIdIn(ids).stream()
        .sorted(Comparator.comparing(Course::getCreatedAt).reversed())
        .toList();
  }

  private void apply(Course course, UpsertCourseRequest request) {
    if (request.priceInr().compareTo(BigDecimal.ONE) < 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Price must be at least 1 INR");
    }
    if (!request.endAt().isAfter(request.startAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Course end must be after the start");
    }
    course.setTitle(request.title().trim());
    course.setDescription(clean(request.description()));
    course.setPriceInr(request.priceInr());
    course.setStartAt(request.startAt());
    course.setEndAt(request.endAt());
    course.setPublished(request.published());
  }

  private CourseSummary summary(AuthenticatedUser user, Course course) {
    AccessState state = access.stateFor(user, course);
    return new CourseSummary(
        course.getId(),
        course.getTitle(),
        course.getDescription(),
        course.getPriceInr(),
        course.getStartAt(),
        course.getEndAt(),
        course.isPublished(),
        state.name(),
        state.enrolled(),
        relation(user, state));
  }

  private CourseDetail detail(AuthenticatedUser user, Course course) {
    CourseSummary card = summary(user, course);
    boolean hideFolders = user.role() == Role.STUDENT && !card.enrolled() && !course.isPublished();
    List<SubjectResponse> folder = hideFolders
        ? List.of()
        : subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
            .map(subject -> subjectResponse(subject, false, List.of()))
            .toList();
    List<TeacherAssignmentResponse> assigned = teachers.findByCourseId(course.getId()).stream()
        .map(row -> new TeacherAssignmentResponse(row.getId(), row.getTeacherId(), row.getSubjectId()))
        .toList();
    return new CourseDetail(
        card.id(),
        card.title(),
        card.description(),
        card.priceInr(),
        card.startAt(),
        card.endAt(),
        card.published(),
        card.access(),
        card.enrolled(),
        card.relation(),
        folder,
        user.role() == Role.STUDENT ? List.of() : assigned);
  }

  static SubjectResponse subjectResponse(Subject subject, boolean locked, List<com.fairyland.academic.dto.AcademicDtos.MaterialResponse> files) {
    return new SubjectResponse(
        subject.getId(),
        subject.getCourseId(),
        subject.getTitle(),
        subject.getDescription(),
        subject.getSortOrder(),
        locked,
        files);
  }

  private static String relation(AuthenticatedUser user, AccessState state) {
    if (user.role().isAdmin()) {
      return "MANAGING";
    }
    if (user.role() == Role.TEACHER && state == AccessState.ACTIVE) {
      return "TEACHING";
    }
    if (state.enrolled()) {
      return "ENROLLED";
    }
    return "CATALOG";
  }

  private static String clean(String value) {
    if (value == null || value.isBlank()) {
      return "";
    }
    return value.trim();
  }

  public List<UUID> recipientIds(UUID courseId) {
    ArrayList<UUID> ids = new ArrayList<>();
    enrollments.findByCourseId(courseId).forEach(row -> ids.add(row.getStudentId()));
    teachers.findByCourseId(courseId).forEach(row -> ids.add(row.getTeacherId()));
    return ids.stream().distinct().toList();
  }
}
