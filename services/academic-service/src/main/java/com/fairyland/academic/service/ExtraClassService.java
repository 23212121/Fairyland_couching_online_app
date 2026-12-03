package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.SchoolExtraClass;
import com.fairyland.academic.domain.SchoolExtraClassAttendance;
import com.fairyland.academic.domain.SchoolExtraClassStudent;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassAttendanceMark;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassRescheduleRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassStudentView;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassView;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.SchoolExtraClassAttendanceRepository;
import com.fairyland.academic.repo.SchoolExtraClassRepository;
import com.fairyland.academic.repo.SchoolExtraClassStudentRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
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
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ExtraClassService {
  private static final Set<String> PURPOSES = Set.of("REVISION", "REMEDIAL", "DOUBT", "EXAM_PREP");

  private final SchoolExtraClassRepository extraClasses;
  private final SchoolExtraClassStudentRepository extraStudents;
  private final SchoolExtraClassAttendanceRepository attendance;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionEnrollmentRepository enrollments;
  private final StudentRecordRepository studentRecords;
  private final ClassPeriodRepository periods;
  private final IdentityClient identity;

  @Autowired
  public ExtraClassService(
      SchoolExtraClassRepository extraClasses,
      SchoolExtraClassStudentRepository extraStudents,
      SchoolExtraClassAttendanceRepository attendance,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionEnrollmentRepository enrollments,
      StudentRecordRepository studentRecords,
      ClassPeriodRepository periods,
      IdentityClient identity) {
    this.extraClasses = extraClasses;
    this.extraStudents = extraStudents;
    this.attendance = attendance;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.enrollments = enrollments;
    this.studentRecords = studentRecords;
    this.periods = periods;
    this.identity = identity;
  }

  public List<ExtraClassView> list(AuthenticatedUser user, UUID classId) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<SchoolExtraClass> rows = classId == null
        ? extraClasses.findAllByOrderBySessionDateDescStartTimeAsc()
        : extraClasses.findByClassIdOrderBySessionDateDescStartTimeAsc(classId);
    if (!user.role().isAdmin()) {
      rows = rows.stream().filter(row -> user.id().equals(row.getTeacherId())).toList();
    }
    Map<UUID, String> teacherNames = teacherNames();
    Map<UUID, String> studentNames = studentNames();
    return rows.stream().map(row -> toView(row, teacherNames, studentNames, false)).toList();
  }

  @Transactional
  public ExtraClassView schedule(AuthenticatedUser user, ExtraClassRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeClass grade = classes.findById(body.classId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
    requireTeacher(body.teacherId());
    String purpose = normalizePurpose(body.purpose());
    LocalDate date = parseDate(body.sessionDate());
    String start = parseTime(body.startTime());
    String end = parseTime(body.endTime());
    if (!start.isEmpty() && !end.isEmpty() && toMinutes(end) <= toMinutes(start)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End time must be after start time");
    }
    String conflict = conflictDetail(null, body.teacherId(), date, start, end, body.room());
    if (conflict != null) {
      throw new ApiException(HttpStatus.CONFLICT, conflict);
    }
    SchoolExtraClass row = new SchoolExtraClass();
    row.setClassId(body.classId());
    row.setSubjectId(body.subjectId());
    row.setTeacherId(body.teacherId());
    row.setPurpose(purpose);
    row.setSessionDate(date);
    row.setStartTime(start);
    row.setEndTime(end);
    row.setRoom(blankToNull(body.room()));
    row.setStatus("SCHEDULED");
    row.setSelectAllStudents(body.selectAllStudents());
    row.setNotifyStudents(body.notifyStudents());
    row.setNotifyParents(body.notifyParents());
    row.setNotes(blankToNull(body.notes()));
    extraClasses.save(row);
    saveStudents(row, body.selectAllStudents(), body.studentUserIds());
    if (body.notifyStudents() || body.notifyParents()) {
      row.setNotifiedAt(Instant.now());
      extraClasses.save(row);
    }
    return toView(row, teacherNames(), studentNames(), false);
  }

  @Transactional
  public ExtraClassView updateStatus(AuthenticatedUser user, UUID id, String status) {
    AccessGuard.requireAdmin(user);
    SchoolExtraClass row = requireExtra(id);
    String next = status == null ? "" : status.trim().toUpperCase();
    if (!Set.of("COMPLETED", "CANCELLED", "SCHEDULED").contains(next)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Status must be completed, cancelled or scheduled");
    }
    row.setStatus(next);
    extraClasses.save(row);
    return toView(row, teacherNames(), studentNames(), false);
  }

  @Transactional
  public ExtraClassView reschedule(AuthenticatedUser user, UUID id, ExtraClassRescheduleRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolExtraClass row = requireExtra(id);
    LocalDate date = parseDate(body.sessionDate());
    String start = parseTime(body.startTime());
    String end = parseTime(body.endTime());
    if (toMinutes(end) <= toMinutes(start)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End time must be after start time");
    }
    String conflict = conflictDetail(row.getId(), row.getTeacherId(), date, start, end, body.room());
    if (conflict != null) {
      throw new ApiException(HttpStatus.CONFLICT, conflict);
    }
    row.setSessionDate(date);
    row.setStartTime(start);
    row.setEndTime(end);
    if (body.room() != null) {
      row.setRoom(blankToNull(body.room()));
    }
    row.setStatus("SCHEDULED");
    extraClasses.save(row);
    return toView(row, teacherNames(), studentNames(), false);
  }

  @Transactional
  public ExtraClassView markAttendance(AuthenticatedUser user, UUID id, List<ExtraClassAttendanceMark> marks) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolExtraClass row = requireExtra(id);
    if (marks == null) {
      marks = List.of();
    }
    for (ExtraClassAttendanceMark mark : marks) {
      if (mark.studentUserId() == null) {
        continue;
      }
      SchoolExtraClassAttendance rec = attendance.findByExtraClassIdAndStudentUserId(id, mark.studentUserId())
          .orElseGet(SchoolExtraClassAttendance::new);
      rec.setExtraClassId(id);
      rec.setStudentUserId(mark.studentUserId());
      rec.setPresent(mark.present());
      rec.setMarkedAt(Instant.now());
      attendance.save(rec);
    }
    return toView(row, teacherNames(), studentNames(), false);
  }

  private void saveStudents(SchoolExtraClass row, boolean selectAll, List<UUID> requested) {
    extraStudents.deleteByExtraClassId(row.getId());
    Set<UUID> ids = new HashSet<>();
    if (selectAll) {
      ids.addAll(classStudentIds(row.getClassId()));
    } else if (requested != null) {
      ids.addAll(requested);
    }
    for (UUID studentId : ids) {
      requireStudent(studentId);
      SchoolExtraClassStudent link = new SchoolExtraClassStudent();
      link.setExtraClassId(row.getId());
      link.setStudentUserId(studentId);
      extraStudents.save(link);
    }
  }

  private List<UUID> classStudentIds(UUID classId) {
    List<UUID> ids = new ArrayList<>();
    for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(classId)) {
      for (SectionEnrollment enrollment : enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE")) {
        ids.add(enrollment.getStudentUserId());
      }
    }
    return ids;
  }

  private String conflictDetail(UUID ignoreId, UUID teacherId, LocalDate date, String start, String end, String room) {
    int startMin = toMinutes(start);
    int endMin = toMinutes(end);
    for (SchoolExtraClass other : extraClasses.findByTeacherIdAndSessionDate(teacherId, date)) {
      if (ignoreId != null && ignoreId.equals(other.getId())) {
        continue;
      }
      if ("CANCELLED".equals(other.getStatus())) {
        continue;
      }
      if (overlaps(startMin, endMin, toMinutes(other.getStartTime()), toMinutes(other.getEndTime()))) {
        return "Teacher is already booked for an extra class at " + other.getStartTime() + "–" + other.getEndTime();
      }
    }
    for (ClassPeriod period : periods.findByTeacherIdOrderByStartTimeAsc(teacherId)) {
      if (overlaps(startMin, endMin, toMinutes(period.getStartTime()), toMinutes(period.getEndTime()))) {
        return "Teacher has a regular timetable slot at " + period.getStartTime() + "–" + period.getEndTime()
            + " (" + period.getSubjectName() + ")";
      }
    }
    if (room != null && !room.isBlank()) {
      for (SchoolExtraClass other : extraClasses.findAll()) {
        if (ignoreId != null && ignoreId.equals(other.getId())) {
          continue;
        }
        if ("CANCELLED".equals(other.getStatus()) || !date.equals(other.getSessionDate())) {
          continue;
        }
        if (room.equalsIgnoreCase(other.getRoom())
            && overlaps(startMin, endMin, toMinutes(other.getStartTime()), toMinutes(other.getEndTime()))) {
          return "Classroom " + room + " is already booked at that time";
        }
      }
    }
    return null;
  }

  private ExtraClassView toView(
      SchoolExtraClass row, Map<UUID, String> teacherNames, Map<UUID, String> studentNames, boolean previewConflict) {
    SchoolGradeClass grade = classes.findById(row.getClassId()).orElse(null);
    String className = grade == null ? "—" : grade.getName();
    String subjectName = null;
    if (row.getSubjectId() != null) {
      subjectName = subjects.findById(row.getSubjectId()).map(SchoolGradeSubject::getSubjectName).orElse(null);
    }
    List<SchoolExtraClassStudent> linked = extraStudents.findByExtraClassId(row.getId());
    Map<UUID, Boolean> presentByStudent = attendance.findByExtraClassId(row.getId()).stream()
        .collect(Collectors.toMap(SchoolExtraClassAttendance::getStudentUserId, SchoolExtraClassAttendance::isPresent, (a, b) -> b));
    List<ExtraClassStudentView> studentViews = new ArrayList<>();
    for (SchoolExtraClassStudent link : linked) {
      StudentRecord record = studentRecords.findByUserId(link.getStudentUserId()).orElse(null);
      studentViews.add(new ExtraClassStudentView(
          link.getStudentUserId(),
          studentNames.getOrDefault(link.getStudentUserId(), record == null ? "Student" : record.getFullName()),
          record == null ? null : record.getStudentCode(),
          presentByStudent.getOrDefault(link.getStudentUserId(), false)));
    }
    String conflict = previewConflict
        ? conflictDetail(row.getId(), row.getTeacherId(), row.getSessionDate(), row.getStartTime(), row.getEndTime(), row.getRoom())
        : null;
    return new ExtraClassView(
        row.getId(),
        row.getClassId(),
        className,
        row.getSubjectId(),
        subjectName,
        row.getTeacherId(),
        teacherNames.getOrDefault(row.getTeacherId(), "Teacher"),
        row.getPurpose(),
        row.getSessionDate().toString(),
        row.getStartTime(),
        row.getEndTime(),
        row.getRoom(),
        row.getStatus(),
        row.isSelectAllStudents(),
        row.isNotifyStudents(),
        row.isNotifyParents(),
        row.getNotes(),
        conflict != null,
        conflict,
        studentViews.size(),
        studentViews);
  }

  private SchoolExtraClass requireExtra(UUID id) {
    return extraClasses.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Extra class not found"));
  }

  private void requireTeacher(UUID id) {
    boolean ok = identity.byRole(Role.TEACHER).stream().anyMatch(t -> t.id().equals(id));
    if (!ok) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid teacher");
    }
  }

  private void requireStudent(UUID id) {
    boolean ok = identity.byRole(Role.STUDENT).stream().anyMatch(t -> t.id().equals(id));
    if (!ok) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid student");
    }
  }

  private Map<UUID, String> teacherNames() {
    return identity.byRole(Role.TEACHER).stream()
        .collect(Collectors.toMap(UserInfo::id, u -> u.fullName() == null || u.fullName().isBlank() ? u.email() : u.fullName(), (a, b) -> a));
  }

  private Map<UUID, String> studentNames() {
    return identity.byRole(Role.STUDENT).stream()
        .collect(Collectors.toMap(UserInfo::id, u -> u.fullName() == null || u.fullName().isBlank() ? u.email() : u.fullName(), (a, b) -> a));
  }

  private static String normalizePurpose(String purpose) {
    String value = purpose == null ? "REVISION" : purpose.trim().toUpperCase().replace(' ', '_');
    if ("EXAM PREPARATION".equals(value) || "EXAM-PREP".equals(value)) {
      value = "EXAM_PREP";
    }
    if (!PURPOSES.contains(value)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Purpose must be revision, remedial, doubt or exam prep");
    }
    return value;
  }

  private static LocalDate parseDate(String raw) {
    try {
      return LocalDate.parse(raw.trim());
    } catch (DateTimeParseException | NullPointerException err) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a valid date");
    }
  }

  private static String parseTime(String raw) {
    if (raw == null || raw.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Start and end time are required");
    }
    String value = raw.trim();
    try {
      LocalTime.parse(value.length() == 5 ? value : value.substring(0, 5));
    } catch (DateTimeParseException | IndexOutOfBoundsException err) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use times like 15:00");
    }
    return value.substring(0, 5);
  }

  private static int toMinutes(String hhmm) {
    if (hhmm == null || hhmm.length() < 5) {
      return 0;
    }
    try {
      return Integer.parseInt(hhmm.substring(0, 2)) * 60 + Integer.parseInt(hhmm.substring(3, 5));
    } catch (NumberFormatException err) {
      return 0;
    }
  }

  private static boolean overlaps(int startA, int endA, int startB, int endB) {
    return startA < endB && startB < endA;
  }

  private static String blankToNull(String value) {
    if (value == null || value.isBlank()) {
      return null;
    }
    return value.trim();
  }
}
