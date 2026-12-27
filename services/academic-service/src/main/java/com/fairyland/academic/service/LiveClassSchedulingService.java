package com.fairyland.academic.service;

import com.fairyland.academic.domain.CatalogSubject;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.LiveClassScheduleDtos.OptionBatch;
import com.fairyland.academic.dto.LiveClassScheduleDtos.OptionChapter;
import com.fairyland.academic.dto.LiveClassScheduleDtos.OptionCourse;
import com.fairyland.academic.dto.LiveClassScheduleDtos.OptionSubject;
import com.fairyland.academic.dto.LiveClassScheduleDtos.OptionTeacher;
import com.fairyland.academic.dto.LiveClassScheduleDtos.ScheduleOptions;
import com.fairyland.academic.repo.CatalogSubjectRepository;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.SubjectRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.BatchInfo;
import com.fairyland.common.dto.InternalDtos.LiveClassScheduleInfo;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class LiveClassSchedulingService {
  private final CourseRepository courses;
  private final CatalogSubjectRepository catalogSubjects;
  private final CourseTeacherRepository courseTeachers;
  private final SubjectRepository subjects;
  private final CourseChapterRepository chapters;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeClassRepository grades;
  private final SectionEnrollmentRepository sectionEnrollments;
  private final AccessService access;
  private final IdentityClient identity;

  public LiveClassSchedulingService(
      CourseRepository courses,
      CatalogSubjectRepository catalogSubjects,
      CourseTeacherRepository courseTeachers,
      SubjectRepository subjects,
      CourseChapterRepository chapters,
      SchoolGradeSectionRepository sections,
      SchoolGradeClassRepository grades,
      SectionEnrollmentRepository sectionEnrollments,
      AccessService access,
      IdentityClient identity) {
    this.courses = courses;
    this.catalogSubjects = catalogSubjects;
    this.courseTeachers = courseTeachers;
    this.subjects = subjects;
    this.chapters = chapters;
    this.sections = sections;
    this.grades = grades;
    this.sectionEnrollments = sectionEnrollments;
    this.access = access;
    this.identity = identity;
  }

  public ScheduleOptions options(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<Course> visible = staffCourses(user);
    List<OptionCourse> courseRows = new ArrayList<>();
    List<OptionSubject> subjectRows = new ArrayList<>();
    List<OptionChapter> chapterRows = new ArrayList<>();
    for (Course course : visible) {
      CatalogSubject catalogSubject = course.getCatalogSubjectId() == null
          ? null
          : catalogSubjects.findById(course.getCatalogSubjectId()).orElse(null);
      courseRows.add(new OptionCourse(
          course.getId(),
          course.getTitle(),
          course.getCatalogSubjectId(),
          catalogSubject == null ? null : catalogSubject.getTitle()));
      for (Subject subject : subjects.findByCourseIdOrderBySortOrderAsc(course.getId())) {
        if (!subject.isActive()) {
          continue;
        }
        if (user.role() == Role.TEACHER && !teacherAssignedToCourseSubject(course, subject.getId(), user.id())) {
          continue;
        }
        subjectRows.add(new OptionSubject(subject.getId(), subject.getTitle(), course.getId()));
        for (CourseChapter chapter : chapters.findBySubjectIdOrderBySortOrderAsc(subject.getId())) {
          if (chapter.isActive()) {
            chapterRows.add(new OptionChapter(chapter.getId(), chapter.getTitle(), subject.getId(), course.getId()));
          }
        }
      }
    }
    Map<UUID, String> teacherNames = teacherNames();
    Map<UUID, OptionTeacher> teacherRows = new LinkedHashMap<>();
    for (Course course : visible) {
      for (CourseTeacher link : courseTeachers.findByCourseId(course.getId())) {
        OptionTeacher existing = teacherRows.get(link.getTeacherId());
        List<UUID> courseIds = existing == null ? new ArrayList<>() : new ArrayList<>(existing.courseIds());
        List<UUID> subjectIds = existing == null ? new ArrayList<>() : new ArrayList<>(existing.catalogSubjectIds());
        if (!courseIds.contains(course.getId())) {
          courseIds.add(course.getId());
        }
        if (link.getSubjectId() != null && !subjectIds.contains(link.getSubjectId())) {
          subjectIds.add(link.getSubjectId());
        }
        teacherRows.put(
            link.getTeacherId(),
            new OptionTeacher(
                link.getTeacherId(),
                teacherNames.getOrDefault(link.getTeacherId(), "Teacher"),
                courseIds,
                subjectIds));
      }
    }
    if (user.role() == Role.TEACHER && !teacherRows.containsKey(user.id())) {
      teacherRows.put(user.id(), new OptionTeacher(user.id(), user.fullName(), List.of(), List.of()));
    }
    UUID lockedTeacherId = user.role() == Role.TEACHER ? user.id() : null;
    String lockedTeacherName = user.role() == Role.TEACHER ? user.fullName() : null;
    return new ScheduleOptions(
        courseRows,
        subjectRows,
        new ArrayList<>(teacherRows.values()),
        List.of(),
        lockedTeacherId,
        lockedTeacherName,
        chapterRows);
  }

  @Transactional
  public LiveClassScheduleInfo validate(
      UUID courseId, UUID catalogSubjectId, UUID teacherId, UUID batchId, UUID actorId) {
    return validate(courseId, catalogSubjectId, null, null, teacherId, actorId);
  }

  @Transactional
  public LiveClassScheduleInfo validate(
      UUID courseId, UUID catalogSubjectId, UUID subjectId, UUID chapterId, UUID teacherId, UUID actorId) {
    if (courseId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course for this live class");
    }
    if (teacherId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the teacher who will conduct this class");
    }
    Course course = courses.findById(courseId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Course not found"));
    Subject courseSubject = resolveCourseSubject(course, subjectId, catalogSubjectId);
    if (!courseSubject.isActive()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This subject is inactive and cannot receive new content");
    }
    if (chapterId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a chapter for this live class");
    }
    CourseChapter chapter = chapters.findById(chapterId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    if (!course.getId().equals(chapter.getCourseId())
        || (chapter.getSubjectId() != null && !courseSubject.getId().equals(chapter.getSubjectId()))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That chapter does not belong to the selected subject");
    }
    UserInfo teacher = identity.user(teacherId);
    if (teacher.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a teacher account");
    }
    if (!teacherAssignedToCourseSubject(course, courseSubject.getId(), teacherId)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That teacher is not assigned to the selected course and subject");
    }
    if (actorId != null) {
      UserInfo actor = identity.user(actorId);
      if (actor.role() == Role.TEACHER && !actorId.equals(teacherId)) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You can only schedule your own class");
      }
      if (actor.role() == Role.TEACHER && !teacherAssignedToCourseSubject(course, courseSubject.getId(), actorId)) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this course");
      }
    }
    return new LiveClassScheduleInfo(
        course.getId(),
        course.getTitle(),
        course.getCatalogSubjectId(),
        courseSubject.getTitle(),
        courseSubject.getId(),
        teacher.id(),
        teacher.fullName(),
        null,
        courseSubject.getTitle(),
        course.getStartAt(),
        course.getEndAt(),
        course.isFree(),
        course.isPublished(),
        chapter.getId(),
        chapter.getTitle());
  }

  public List<UUID> studentBatchIds(UUID studentId) {
    return sectionEnrollments.findByStudentUserIdAndStatus(studentId, "ACTIVE").stream()
        .map(SectionEnrollment::getSectionId)
        .distinct()
        .toList();
  }

  public List<UUID> batchStudentIds(UUID batchId) {
    return sectionEnrollments.findBySectionIdAndStatus(batchId, "ACTIVE").stream()
        .map(SectionEnrollment::getStudentUserId)
        .distinct()
        .toList();
  }

  public BatchInfo batchInfo(UUID batchId) {
    SchoolGradeSection batch = sections.findById(batchId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Batch not found"));
    return new BatchInfo(batch.getId(), batchTitle(batch), className(batch));
  }

  private List<Course> staffCourses(AuthenticatedUser user) {
    List<Course> rows;
    if (user.role().isAdmin()) {
      rows = courses.findAllByOrderByCreatedAtDesc();
    } else {
      List<UUID> ids = courseTeachers.findByTeacherId(user.id()).stream().map(CourseTeacher::getCourseId).distinct().toList();
      rows = ids.isEmpty() ? List.of() : courses.findByIdIn(ids);
    }
    return rows;
  }

  private boolean teacherAssignedToCourseSubject(Course course, UUID subjectId, UUID teacherId) {
    boolean assigned = false;
    for (CourseTeacher link : courseTeachers.findByCourseId(course.getId())) {
      if (!teacherId.equals(link.getTeacherId())) {
        continue;
      }
      assigned = true;
      if (link.getSubjectId() == null || link.getSubjectId().equals(subjectId) || link.getSubjectId().equals(course.getCatalogSubjectId())) {
        return true;
      }
    }
    return assigned && courseTeachers.findByCourseId(course.getId()).stream()
        .filter(link -> teacherId.equals(link.getTeacherId()))
        .allMatch(link -> link.getSubjectId() == null);
  }

  private Subject resolveCourseSubject(Course course, UUID subjectId, UUID catalogSubjectId) {
    if (subjectId != null) {
      Subject subject = subjects.findById(subjectId).orElse(null);
      if (subject != null) {
        if (!course.getId().equals(subject.getCourseId())) {
          throw new ApiException(HttpStatus.BAD_REQUEST, "That subject does not belong to the selected course");
        }
        return subject;
      }
    }
    if (catalogSubjectId != null) {
      Subject byId = subjects.findById(catalogSubjectId).orElse(null);
      if (byId != null) {
        if (!course.getId().equals(byId.getCourseId())) {
          throw new ApiException(HttpStatus.BAD_REQUEST, "That subject does not belong to the selected course");
        }
        return byId;
      }
      CatalogSubject catalogSubject = catalogSubjects.findById(catalogSubjectId).orElse(null);
      if (catalogSubject != null) {
        return subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
            .filter(row -> catalogSubject.getTitle().equalsIgnoreCase(row.getTitle()))
            .findFirst()
            .orElseGet(() -> ensureCourseSubject(course, catalogSubject.getTitle()));
      }
    }
    return subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
        .findFirst()
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Choose a subject for this live class"));
  }

  private Subject ensureCourseSubject(Course course, String title) {
    Subject row = new Subject();
    row.setCourseId(course.getId());
    row.setTitle(title);
    row.setSortOrder(subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).size());
    row.setActive(true);
    return subjects.save(row);
  }

  private Map<UUID, String> teacherNames() {
    Map<UUID, String> names = new LinkedHashMap<>();
    try {
      for (UserInfo user : identity.byRole(Role.TEACHER)) {
        names.put(user.id(), user.fullName() == null || user.fullName().isBlank() ? "Teacher" : user.fullName());
      }
    } catch (RuntimeException ignored) {
    }
    return names;
  }

  private String batchTitle(SchoolGradeSection batch) {
    if (batch.getDisplayName() != null && !batch.getDisplayName().isBlank()) {
      return batch.getDisplayName();
    }
    String className = className(batch);
    if (className.isBlank()) {
      return batch.getName();
    }
    return className + " · " + batch.getName();
  }

  private String className(SchoolGradeSection batch) {
    return grades.findById(batch.getClassId()).map(SchoolGradeClass::getName).orElse("");
  }
}
