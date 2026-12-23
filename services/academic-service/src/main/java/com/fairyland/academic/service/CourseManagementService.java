package com.fairyland.academic.service;

import com.fairyland.academic.domain.CatalogSubject;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.CourseLesson;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.CourseManagementDtos.CourseChapterSummary;
import com.fairyland.academic.dto.CourseManagementDtos.CourseManagementCard;
import com.fairyland.academic.dto.CourseManagementDtos.CourseOverview;
import com.fairyland.academic.dto.CourseManagementDtos.CourseStatistics;
import com.fairyland.academic.dto.CourseManagementDtos.CourseStudentRow;
import com.fairyland.academic.dto.CourseManagementDtos.CourseTeacherRow;
import com.fairyland.academic.repo.CatalogSubjectRepository;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CourseLessonRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.LessonProgressRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class CourseManagementService {
  private final AccessService access;
  private final CatalogService catalog;
  private final CatalogSubjectRepository catalogSubjects;
  private final CourseChapterRepository chapters;
  private final CourseLessonRepository lessons;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final LessonProgressRepository progress;
  private final IdentityClient identity;

  public CourseManagementService(
      AccessService access,
      CatalogService catalog,
      CatalogSubjectRepository catalogSubjects,
      CourseChapterRepository chapters,
      CourseLessonRepository lessons,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      LessonProgressRepository progress,
      IdentityClient identity) {
    this.access = access;
    this.catalog = catalog;
    this.catalogSubjects = catalogSubjects;
    this.chapters = chapters;
    this.lessons = lessons;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.progress = progress;
    this.identity = identity;
  }

  public List<CourseManagementCard> listCourses(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<Course> rows = catalog.managementCourseRows(user);
    return rows.stream().map(course -> toCard(course)).toList();
  }

  public CourseOverview overview(AuthenticatedUser user, UUID courseId) {
    requireManager(user, courseId);
    Course course = access.requireCourse(courseId);
    CatalogSubject subject = subjectFor(course);
    return new CourseOverview(
        course.getId(),
        course.getTitle(),
        course.getDescription(),
        course.getBannerUrl(),
        subject == null ? null : subject.getTitle(),
        batchLabel(course),
        course.getTeacherDisplayName(),
        course.getCreatedAt(),
        course.isPublished() ? "Active" : "Inactive",
        course.isPublished(),
        course.getApprovalStatus());
  }

  public CourseStatistics statistics(AuthenticatedUser user, UUID courseId) {
    requireManager(user, courseId);
    long students = enrollments.countByCourseId(courseId);
    long teacherCount = teachers.findByCourseId(courseId).stream().map(CourseTeacher::getTeacherId).distinct().count();
    long chapterCount = chapters.countByCourseId(courseId);
    long videos = lessons.countByCourseId(courseId);
    long completed = progress.countByCourseIdAndCompletedTrue(courseId);
    return new CourseStatistics(students, teacherCount, chapterCount, videos, completed);
  }

  public List<CourseTeacherRow> assignedTeachers(AuthenticatedUser user, UUID courseId) {
    requireManager(user, courseId);
    Course course = access.requireCourse(courseId);
    CatalogSubject subject = subjectFor(course);
    long students = enrollments.countByCourseId(courseId);
    String subjectName = subject == null ? null : subject.getTitle();
    String batch = batchLabel(course);
    List<CourseTeacher> links = teachers.findByCourseId(courseId);
    if (links.isEmpty() && course.getTeacherDisplayName() != null) {
      return List.of(new CourseTeacherRow(null, course.getTeacherDisplayName(), null, subjectName, batch, students));
    }
    return links.stream()
        .map(CourseTeacher::getTeacherId)
        .distinct()
        .map(id -> {
          UserInfo teacher = safeUser(id);
          return new CourseTeacherRow(
              id,
              teacher == null ? "Teacher" : teacher.fullName(),
              teacher == null ? null : teacher.email(),
              subjectName,
              batch,
              students);
        })
        .toList();
  }

  public List<CourseStudentRow> students(AuthenticatedUser user, UUID courseId) {
    requireManager(user, courseId);
    return enrollments.findByCourseId(courseId).stream()
        .sorted(Comparator.comparing(Enrollment::getEnrolledAt, Comparator.nullsLast(Comparator.reverseOrder())))
        .map(row -> {
          UserInfo student = safeUser(row.getStudentId());
          return new CourseStudentRow(
              row.getStudentId(),
              student == null ? "Student" : student.fullName(),
              student == null ? null : student.email(),
              row.getStatus() == null ? "ACTIVE" : row.getStatus(),
              row.getEnrolledAt());
        })
        .toList();
  }

  public List<CourseChapterSummary> chapters(AuthenticatedUser user, UUID courseId) {
    requireManager(user, courseId);
    List<CourseChapter> chapterRows = chapters.findByCourseIdOrderBySortOrderAsc(courseId);
    List<CourseLesson> lessonRows = lessons.findByCourseIdOrderBySequenceNoAsc(courseId);
    List<CourseChapterSummary> result = new ArrayList<>();
    for (CourseChapter chapter : chapterRows) {
      List<LessonView> items = lessonRows.stream()
          .filter(lesson -> chapter.getId().equals(lesson.getChapterId()))
          .map(lesson -> catalog.staffLessonView(lesson))
          .toList();
      result.add(new CourseChapterSummary(
          chapter.getId(),
          chapter.getTitle(),
          chapter.getDescription(),
          chapter.getSortOrder(),
          items.size(),
          items));
    }
    return result;
  }

  public List<LessonView> chapterVideos(AuthenticatedUser user, UUID chapterId) {
    CourseChapter chapter = chapters.findById(chapterId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    requireManager(user, chapter.getCourseId());
  return lessons.findByCourseIdOrderBySequenceNoAsc(chapter.getCourseId()).stream()
        .filter(lesson -> chapterId.equals(lesson.getChapterId()))
        .map(lesson -> catalog.staffLessonView(lesson))
        .toList();
  }

  private CourseManagementCard toCard(Course course) {
    CatalogSubject subject = subjectFor(course);
    long students = enrollments.countByCourseId(course.getId());
    int chapterCount = (int) chapters.countByCourseId(course.getId());
    int videoCount = (int) lessons.countByCourseId(course.getId());
    return new CourseManagementCard(
        course.getId(),
        course.getTitle(),
        course.getDescription(),
        course.getBannerUrl(),
        subject == null ? null : subject.getTitle(),
        batchLabel(course),
        course.getTeacherDisplayName(),
        chapterCount,
        videoCount,
        students,
        course.isPublished() ? "Active" : "Inactive",
        course.isPublished(),
        course.getCreatedAt());
  }

  private CatalogSubject subjectFor(Course course) {
    if (course.getCatalogSubjectId() == null) {
      return null;
    }
    return catalogSubjects.findById(course.getCatalogSubjectId()).orElse(null);
  }

  private static String batchLabel(Course course) {
    if (course.getClassName() != null && !course.getClassName().isBlank()) {
      return course.getClassName().trim();
    }
    if (course.getSectionName() != null && !course.getSectionName().isBlank()) {
      return course.getSectionName().trim();
    }
    return null;
  }

  private void requireManager(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (user.role().isAdmin()) {
      access.requireCourse(courseId);
      return;
    }
    if (user.role() != Role.TEACHER || !teachers.existsByCourseIdAndTeacherId(courseId, user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this course");
    }
    access.requireCourse(courseId);
  }

  private UserInfo safeUser(UUID id) {
    try {
      return identity.user(id);
    } catch (RuntimeException ex) {
      return null;
    }
  }
}