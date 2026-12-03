package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.SchoolExtraClass;
import com.fairyland.academic.domain.SchoolExtraClassStudent;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.dto.AcademicDtos.CoachingHomeResponse;
import com.fairyland.academic.dto.AcademicDtos.CoachingSession;
import com.fairyland.academic.dto.AcademicDtos.CoachingSubject;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.SchoolExtraClassRepository;
import com.fairyland.academic.repo.SchoolExtraClassStudentRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.service.ClassCatalogService.TeacherAssignmentScope;
import com.fairyland.common.Role;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class CoachingHomeService {
  private static final ZoneId ZONE = ZoneId.of("Asia/Kolkata");

  private final ClassCatalogService catalog;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionEnrollmentRepository enrollments;
  private final ClassPeriodRepository periods;
  private final SchoolExtraClassRepository extraClasses;
  private final SchoolExtraClassStudentRepository extraStudents;

  public CoachingHomeService(
      ClassCatalogService catalog,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionEnrollmentRepository enrollments,
      ClassPeriodRepository periods,
      SchoolExtraClassRepository extraClasses,
      SchoolExtraClassStudentRepository extraStudents) {
    this.catalog = catalog;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.enrollments = enrollments;
    this.periods = periods;
    this.extraClasses = extraClasses;
    this.extraStudents = extraStudents;
  }

  public CoachingHomeResponse home(AuthenticatedUser user) {
    if (user.role() == Role.STUDENT) {
      return studentHome(user);
    }
    return staffHome(user);
  }

  private CoachingHomeResponse studentHome(AuthenticatedUser user) {
    String className = null;
    String sectionName = null;
    Set<UUID> classIds = new HashSet<>();
    Set<String> classNames = new HashSet<>();
    List<CoachingSubject> subjectRows = new ArrayList<>();
    for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(user.id(), "ACTIVE")) {
      SchoolGradeSection section = sections.findById(enrollment.getSectionId()).orElse(null);
      if (section == null) {
        continue;
      }
      SchoolGradeClass grade = classes.findById(section.getClassId()).orElse(null);
      if (grade == null) {
        continue;
      }
      classIds.add(grade.getId());
      classNames.add(grade.getName());
      classNames.add(grade.getCode());
      if (className == null) {
        className = grade.getName();
        sectionName = section.getName();
      }
      for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(grade.getId())) {
        subjectRows.add(new CoachingSubject(subject.getId(), subject.getSubjectName(), grade.getName(), null));
      }
    }
    List<CoachingSession> sessions = sessionsFor(user, classIds, classNames, false, sectionName);
    LocalDate today = LocalDate.now(ZONE);
    int classesToday = (int) sessions.stream().filter(row -> sameDay(row.startAt(), today)).count();
    boolean extra = sessions.stream().anyMatch(row -> "EXTRA".equals(row.source()) && sameDay(row.startAt(), today));
    return new CoachingHomeResponse(className, sectionName, 0, classesToday, extra, subjectRows, sessions);
  }

  private CoachingHomeResponse staffHome(AuthenticatedUser user) {
    TeacherAssignmentScope scope = catalog.assignmentScope(user);
    Set<UUID> studentIds = catalog.assignedStudentUserIds(user);
    int studentCount = studentIds == null ? 0 : studentIds.size();
    Set<UUID> classIds = new HashSet<>(scope.classIds());
    Set<String> classNames = new HashSet<>();
    List<CoachingSubject> subjectRows = new ArrayList<>();
    if (scope.fullAccess()) {
      for (SchoolGradeClass grade : classes.findAll()) {
        classIds.add(grade.getId());
        classNames.add(grade.getName());
        classNames.add(grade.getCode());
      }
    } else {
      for (SchoolGradeClass grade : classes.findAllById(classIds)) {
        classNames.add(grade.getName());
        classNames.add(grade.getCode());
      }
    }
    Set<UUID> subjectIds = new HashSet<>(scope.subjectIds());
    if (scope.fullAccess()) {
      for (SchoolGradeSubject subject : subjects.findAll()) {
        subjectIds.add(subject.getId());
      }
    }
    for (SchoolGradeSubject subject : subjects.findAllById(subjectIds)) {
      String className = classes.findById(subject.getClassId()).map(SchoolGradeClass::getName).orElse(null);
      subjectRows.add(new CoachingSubject(subject.getId(), subject.getSubjectName(), className, null));
    }
    subjectRows.sort(Comparator.comparing(CoachingSubject::name, String.CASE_INSENSITIVE_ORDER));
    List<CoachingSession> sessions = sessionsFor(user, classIds, classNames, true, null);
    LocalDate today = LocalDate.now(ZONE);
    int classesToday = (int) sessions.stream().filter(row -> sameDay(row.startAt(), today)).count();
    boolean extra = sessions.stream().anyMatch(row -> "EXTRA".equals(row.source()) && sameDay(row.startAt(), today));
    return new CoachingHomeResponse(null, null, studentCount, classesToday, extra, subjectRows, sessions);
  }

  private List<CoachingSession> sessionsFor(
      AuthenticatedUser user, Set<UUID> classIds, Set<String> classNames, boolean staff, String sectionName) {
    LocalDate startDay = LocalDate.now(ZONE).minusDays(2);
    LocalDate endDay = LocalDate.now(ZONE).plusDays(9);
    List<CoachingSession> rows = new ArrayList<>();
    for (ClassPeriod period : periods.findAll()) {
      if (staff && user.role() == Role.TEACHER && !user.id().equals(period.getTeacherId())) {
        continue;
      }
      if (!staff && !periodForStudent(period.getClassName(), classNames, sectionName)) {
        continue;
      }
      for (LocalDate day = startDay; !day.isAfter(endDay); day = day.plusDays(1)) {
        rows.add(
            new CoachingSession(
                "period-" + period.getId() + "-" + day,
                "PERIOD",
                period.getSubjectName(),
                period.getSubjectName(),
                period.getClassName(),
                null,
                at(day, period.getStartTime()),
                at(day, period.getEndTime()),
                false));
      }
    }
    for (SchoolExtraClass extra : extraClasses.findAll()) {
      if ("CANCELLED".equalsIgnoreCase(extra.getStatus()) || extra.getSessionDate() == null) {
        continue;
      }
      if (extra.getSessionDate().isBefore(startDay) || extra.getSessionDate().isAfter(endDay)) {
        continue;
      }
      if (staff && user.role() == Role.TEACHER && !user.id().equals(extra.getTeacherId())) {
        continue;
      }
      if (!staff) {
        if (!classIds.contains(extra.getClassId()) || !extraForStudent(extra, user.id())) {
          continue;
        }
      } else if (user.role() == Role.TEACHER && !classIds.isEmpty() && !classIds.contains(extra.getClassId()) && !user.id().equals(extra.getTeacherId())) {
        continue;
      }
      SchoolGradeClass grade = classes.findById(extra.getClassId()).orElse(null);
      String className = grade == null ? null : grade.getName();
      String subjectName = extra.getSubjectId() == null
          ? extra.getPurpose()
          : subjects.findById(extra.getSubjectId()).map(SchoolGradeSubject::getSubjectName).orElse(extra.getPurpose());
      String title = extra.getPurpose() == null || extra.getPurpose().isBlank() ? "Extra class" : extra.getPurpose();
      rows.add(
          new CoachingSession(
              extra.getId().toString(),
              "EXTRA",
              title,
              subjectName,
              className,
              extra.getRoom(),
              at(extra.getSessionDate(), extra.getStartTime()),
              at(extra.getSessionDate(), extra.getEndTime()),
              false));
    }
    rows.sort(Comparator.comparing(CoachingSession::startAt, Comparator.nullsLast(Comparator.naturalOrder())));
    return rows;
  }

  private boolean extraForStudent(SchoolExtraClass extra, UUID studentId) {
    if (extra.isSelectAllStudents()) {
      return true;
    }
    for (SchoolExtraClassStudent link : extraStudents.findByExtraClassId(extra.getId())) {
      if (studentId.equals(link.getStudentUserId())) {
        return true;
      }
    }
    return false;
  }

  private static boolean sameDay(Instant instant, LocalDate day) {
    return instant != null && instant.atZone(ZONE).toLocalDate().equals(day);
  }

  private static Instant at(LocalDate day, String clock) {
    LocalTime time;
    try {
      time = LocalTime.parse(clock == null || clock.isBlank() ? "00:00" : clock.trim());
    } catch (Exception ex) {
      time = LocalTime.MIDNIGHT;
    }
    return day.atTime(time).atZone(ZONE).toInstant();
  }

  private static boolean periodForStudent(String periodClass, Set<String> classNames, String sectionName) {
    if (periodClass == null || classNames == null || classNames.isEmpty()) {
      return false;
    }
    String left = norm(periodClass);
    for (String name : classNames) {
      String right = norm(name);
      if (left.isEmpty() || right.isEmpty()) {
        continue;
      }
      if (left.equals(right)) {
        return true;
      }
      if (sectionName != null && !sectionName.isBlank()) {
        String withSection = norm(name + "-" + sectionName);
        String withSpace = norm(name + " " + sectionName);
        if (left.equals(withSection) || left.equals(withSpace)) {
          return true;
        }
      }
    }
    return false;
  }

  private static String norm(String raw) {
    if (raw == null) {
      return "";
    }
    String value = raw.trim().toLowerCase(Locale.ROOT).replaceAll("\\s+", " ");
    if (value.startsWith("class ")) {
      value = value.substring(6).trim();
    }
    return value;
  }
}
