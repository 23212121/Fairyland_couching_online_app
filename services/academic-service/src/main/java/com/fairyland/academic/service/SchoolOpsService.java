package com.fairyland.academic.service;

import com.fairyland.academic.domain.SchoolCalendarEvent;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SchoolHomework;
import com.fairyland.academic.domain.SchoolHomeworkSubmission;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.dto.SchoolOpsDtos.EventRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.EventView;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkGradeRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkSubmitRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkView;
import com.fairyland.academic.dto.SchoolOpsDtos.SubmissionView;
import com.fairyland.academic.repo.SchoolCalendarEventRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SchoolHomeworkRepository;
import com.fairyland.academic.repo.SchoolHomeworkSubmissionRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SchoolOpsService {
  private final SchoolHomeworkRepository homework;
  private final SchoolHomeworkSubmissionRepository submissions;
  private final SchoolCalendarEventRepository events;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionEnrollmentRepository enrollments;
  private final StudentRecordRepository students;
  private final IdentityClient identity;
  private final SchoolStudentNoticeService studentNotices;

  public SchoolOpsService(
      SchoolHomeworkRepository homework,
      SchoolHomeworkSubmissionRepository submissions,
      SchoolCalendarEventRepository events,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionEnrollmentRepository enrollments,
      StudentRecordRepository students,
      IdentityClient identity,
      SchoolStudentNoticeService studentNotices) {
    this.homework = homework;
    this.submissions = submissions;
    this.events = events;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.enrollments = enrollments;
    this.students = students;
    this.identity = identity;
    this.studentNotices = studentNotices;
  }

  public List<HomeworkView> listHomework(AuthenticatedUser user) {
    if (user.isCoachingStudent()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This feature is for school students");
    }
    List<SchoolHomework> rows;
    if (user.role().isAdmin()) {
      rows = homework.findAllByOrderByDueAtAsc();
    } else if (user.role() == Role.TEACHER) {
      rows = homework.findByTeacherIdOrderByDueAtAsc(user.id());
    } else {
      Set<UUID> classIds = new HashSet<>();
      Set<UUID> sectionIds = new HashSet<>();
      for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(user.id(), "ACTIVE")) {
        sectionIds.add(enrollment.getSectionId());
        sections.findById(enrollment.getSectionId()).ifPresent(section -> classIds.add(section.getClassId()));
      }
      if (classIds.isEmpty()) {
        return List.of();
      }
      rows = new ArrayList<>();
      for (SchoolHomework item : homework.findByClassIdInOrderByDueAtAsc(classIds)) {
        if (item.getSectionId() == null || sectionIds.contains(item.getSectionId())) {
          rows.add(item);
        }
      }
    }
    return rows.stream().map(item -> toHomework(item, user)).toList();
  }

  @Transactional
  public HomeworkView createHomework(AuthenticatedUser user, HomeworkRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolGradeClass grade = classes.findById(request.classId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
    if (request.sectionId() != null) {
      SchoolGradeSection section = sections.findById(request.sectionId())
          .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Section not found"));
      if (!section.getClassId().equals(grade.getId())) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Section does not belong to that class");
      }
    }
    SchoolHomework row = new SchoolHomework();
    row.setClassId(request.classId());
    row.setSectionId(request.sectionId());
    row.setSubjectId(request.subjectId());
    row.setTeacherId(user.id());
    row.setTitle(request.title().trim());
    row.setInstructions(clean(request.instructions()));
    row.setDueAt(request.dueAt());
    row.setStatus("OPEN");
    SchoolHomework saved = homework.save(row);
    for (UUID studentId : assignedStudents(saved)) {
      studentNotices.notifyStudent(
          studentId,
          "HOMEWORK",
          "New homework assigned",
          saved.getTitle() + (saved.getDueAt() == null ? "" : " · due " + saved.getDueAt()),
          "/school/student/homework",
          saved.getId().toString());
    }
    return toHomework(saved, user);
  }

  @Transactional
  public HomeworkView submitHomework(AuthenticatedUser user, UUID homeworkId, HomeworkSubmitRequest request) {
    AccessGuard.requireSchoolStudent(user);
    SchoolHomework item = requireHomework(homeworkId);
    if (!"OPEN".equals(item.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This homework is closed");
    }
    if (!studentCanSee(user.id(), item)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This homework is not assigned to you");
    }
    SchoolHomeworkSubmission row = submissions.findByHomeworkIdAndStudentUserId(homeworkId, user.id())
        .orElseGet(SchoolHomeworkSubmission::new);
    row.setHomeworkId(homeworkId);
    row.setStudentUserId(user.id());
    row.setAnswerText(request.answerText().trim());
    row.setStatus("SUBMITTED");
    row.setSubmittedAt(Instant.now());
    submissions.save(row);
    studentNotices.notifyStudent(
        user.id(),
        "HOMEWORK",
        "Homework submitted",
        "You submitted \"" + item.getTitle() + "\". Waiting for teacher review.",
        "/school/student/homework",
        item.getId() + "-submitted");
    return toHomework(item, user);
  }

  public List<SubmissionView> homeworkSubmissions(AuthenticatedUser user, UUID homeworkId) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolHomework item = requireHomework(homeworkId);
    if (!user.role().isAdmin() && !item.getTeacherId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only review homework you created");
    }
    return submissions.findByHomeworkIdOrderByCreatedAtAsc(homeworkId).stream()
        .map(this::toSubmission)
        .toList();
  }

  @Transactional
  public SubmissionView gradeHomework(AuthenticatedUser user, UUID homeworkId, UUID studentUserId, HomeworkGradeRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolHomework item = requireHomework(homeworkId);
    if (!user.role().isAdmin() && !item.getTeacherId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only grade homework you created");
    }
    SchoolHomeworkSubmission row = submissions.findByHomeworkIdAndStudentUserId(homeworkId, studentUserId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "No submission from this student"));
    row.setMarks(request.marks());
    row.setRemarks(clean(request.remarks()));
    row.setStatus("GRADED");
    SubmissionView view = toSubmission(submissions.save(row));
    studentNotices.notifyStudent(
        studentUserId,
        "HOMEWORK",
        "Your assignment has been reviewed",
        item.getTitle() + (request.marks() == null ? "" : " · marks " + request.marks()),
        "/school/student/homework",
        item.getId() + "-graded");
    return view;
  }

  @Transactional
  public void closeHomework(AuthenticatedUser user, UUID homeworkId) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolHomework item = requireHomework(homeworkId);
    if (!user.role().isAdmin() && !item.getTeacherId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only close homework you created");
    }
    item.setStatus("CLOSED");
    homework.save(item);
  }

  public List<EventView> listEvents(AuthenticatedUser user, LocalDate from, LocalDate to) {
    if (user.isCoachingStudent()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This feature is for school students");
    }
    LocalDate start = from == null ? LocalDate.now().minusDays(7) : from;
    LocalDate end = to == null ? LocalDate.now().plusMonths(6) : to;
    return events.findByEventDateBetweenOrderByEventDateAsc(start, end).stream()
        .filter(item -> visibleTo(user, item))
        .map(this::toEvent)
        .toList();
  }

  @Transactional
  public EventView createEvent(AuthenticatedUser user, EventRequest request) {
    AccessGuard.requireAdmin(user);
    SchoolCalendarEvent row = new SchoolCalendarEvent();
    row.setTitle(request.title().trim());
    row.setEventDate(request.eventDate());
    row.setEventType(normalizeType(request.eventType()));
    row.setAudience(normalizeAudience(request.audience()));
    row.setDescription(clean(request.description()));
    row.setCreatedBy(user.id());
    SchoolCalendarEvent saved = events.save(row);
    String category = "EXAM".equalsIgnoreCase(saved.getEventType()) ? "EXAMINATION" : "EVENTS";
    String link = "EXAM".equalsIgnoreCase(saved.getEventType()) ? "/school/student/exams" : "/school/student/events";
    for (UUID studentId : allEnrolledStudents()) {
      studentNotices.notifyStudent(
          studentId,
          category,
          saved.getTitle(),
          saved.getDescription() == null || saved.getDescription().isBlank()
              ? saved.getEventType() + " on " + saved.getEventDate()
              : saved.getDescription(),
          link,
          saved.getId().toString());
    }
    return toEvent(saved);
  }

  @Transactional
  public void deleteEvent(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    if (!events.existsById(id)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Event not found");
    }
    events.deleteById(id);
  }

  private SchoolHomework requireHomework(UUID id) {
    return homework.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Homework not found"));
  }

  private boolean studentCanSee(UUID studentUserId, SchoolHomework item) {
    for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(studentUserId, "ACTIVE")) {
      SchoolGradeSection section = sections.findById(enrollment.getSectionId()).orElse(null);
      if (section == null) continue;
      if (!section.getClassId().equals(item.getClassId())) continue;
      if (item.getSectionId() == null || item.getSectionId().equals(section.getId())) {
        return true;
      }
    }
    return false;
  }

  private HomeworkView toHomework(SchoolHomework item, AuthenticatedUser user) {
    SchoolGradeClass grade = classes.findById(item.getClassId()).orElse(null);
    SchoolGradeSection section = item.getSectionId() == null ? null : sections.findById(item.getSectionId()).orElse(null);
    SchoolGradeSubject subject = item.getSubjectId() == null ? null : subjects.findById(item.getSubjectId()).orElse(null);
    String teacherName = teacherName(item.getTeacherId());
    long submitted = submissions.countByHomeworkIdAndStatus(item.getId(), "SUBMITTED")
        + submissions.countByHomeworkIdAndStatus(item.getId(), "GRADED");
    long pending = 0;
    if (user.role() != Role.STUDENT) {
      Set<UUID> assigned = assignedStudents(item);
      pending = Math.max(assigned.size() - submitted, 0);
    }
    String myStatus = null;
    String myAnswer = null;
    Integer myMarks = null;
    String myRemarks = null;
    if (user.role() == Role.STUDENT) {
      SchoolHomeworkSubmission mine = submissions.findByHomeworkIdAndStudentUserId(item.getId(), user.id()).orElse(null);
      if (mine != null) {
        myStatus = mine.getStatus();
        myAnswer = mine.getAnswerText();
        myMarks = mine.getMarks();
        myRemarks = mine.getRemarks();
      } else {
        myStatus = "PENDING";
      }
    }
    return new HomeworkView(
        item.getId(),
        item.getClassId(),
        grade == null ? "" : grade.getName(),
        item.getSectionId(),
        section == null ? "All sections" : section.getName(),
        item.getSubjectId(),
        subject == null ? "" : subject.getSubjectName(),
        item.getTeacherId(),
        teacherName,
        item.getTitle(),
        item.getInstructions(),
        item.getDueAt(),
        item.getStatus(),
        item.getCreatedAt(),
        submitted,
        pending,
        myStatus,
        myAnswer,
        myMarks,
        myRemarks);
  }

  private Set<UUID> allEnrolledStudents() {
    Set<UUID> ids = new HashSet<>();
    for (SectionEnrollment row : enrollments.findAll()) {
      if ("ACTIVE".equalsIgnoreCase(row.getStatus())) {
        ids.add(row.getStudentUserId());
      }
    }
    return ids;
  }

  private Set<UUID> assignedStudents(SchoolHomework item) {
    Set<UUID> ids = new HashSet<>();
    if (item.getSectionId() != null) {
      enrollments.findBySectionIdAndStatus(item.getSectionId(), "ACTIVE")
          .forEach(row -> ids.add(row.getStudentUserId()));
      return ids;
    }
    for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(item.getClassId())) {
      enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE")
          .forEach(row -> ids.add(row.getStudentUserId()));
    }
    return ids;
  }

  private SubmissionView toSubmission(SchoolHomeworkSubmission row) {
    String name = students.findByUserId(row.getStudentUserId()).map(s -> s.getFullName()).orElse("Student");
    return new SubmissionView(
        row.getId(),
        row.getHomeworkId(),
        row.getStudentUserId(),
        name,
        row.getAnswerText(),
        row.getStatus(),
        row.getMarks(),
        row.getRemarks(),
        row.getSubmittedAt());
  }

  private EventView toEvent(SchoolCalendarEvent item) {
    return new EventView(
        item.getId(),
        item.getTitle(),
        item.getEventDate(),
        item.getEventType(),
        item.getAudience(),
        item.getDescription(),
        item.getCreatedBy());
  }

  private boolean visibleTo(AuthenticatedUser user, SchoolCalendarEvent item) {
    String audience = item.getAudience() == null ? "ALL" : item.getAudience();
    if ("ALL".equals(audience)) return true;
    if (user.role().isAdmin()) return true;
    if ("TEACHERS".equals(audience)) return user.role() == Role.TEACHER;
    if ("STUDENTS".equals(audience)) return user.role() == Role.STUDENT;
    return true;
  }

  private String teacherName(UUID teacherId) {
    try {
      UserInfo info = identity.user(teacherId);
      return info.fullName() == null || info.fullName().isBlank() ? info.email() : info.fullName();
    } catch (RuntimeException ex) {
      return "Teacher";
    }
  }

  private static String normalizeType(String raw) {
    String value = raw == null || raw.isBlank() ? "EVENT" : raw.trim().toUpperCase(Locale.ROOT);
    if (!Set.of("EVENT", "HOLIDAY", "EXAM", "PTM", "SPORTS", "OTHER").contains(value)) {
      return "EVENT";
    }
    return value;
  }

  private static String normalizeAudience(String raw) {
    String value = raw == null || raw.isBlank() ? "ALL" : raw.trim().toUpperCase(Locale.ROOT);
    if (!Set.of("ALL", "STUDENTS", "TEACHERS", "PARENTS").contains(value)) {
      return "ALL";
    }
    return value;
  }

  private static String clean(String value) {
    return value == null ? "" : value.trim();
  }
}
