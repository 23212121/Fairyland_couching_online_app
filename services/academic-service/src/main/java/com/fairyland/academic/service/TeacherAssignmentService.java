package com.fairyland.academic.service;

import com.fairyland.academic.domain.AssignmentSettings;
import com.fairyland.academic.domain.ClassAssignmentRequest;
import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.ClassScheduleHistory;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.SectionSubjectTeacher;
import com.fairyland.academic.domain.StudentAcademicHistory;
import com.fairyland.academic.domain.StudentAcademicRecord;
import com.fairyland.academic.domain.TeacherSubject;
import com.fairyland.academic.dto.AssignmentDtos.AssignRequest;
import com.fairyland.academic.dto.AssignmentDtos.AssignResult;
import com.fairyland.academic.dto.AssignmentDtos.AssignmentRequestView;
import com.fairyland.academic.dto.AssignmentDtos.AssignmentRow;
import com.fairyland.academic.dto.AssignmentDtos.AssignmentStats;
import com.fairyland.academic.dto.AssignmentDtos.AvailableClassRow;
import com.fairyland.academic.dto.AssignmentDtos.ConflictBlock;
import com.fairyland.academic.dto.AssignmentDtos.HistoryRow;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceDetail;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceRow;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceUpdate;
import com.fairyland.academic.dto.AssignmentDtos.RequestAssignBody;
import com.fairyland.academic.dto.AssignmentDtos.RescheduleRequest;
import com.fairyland.academic.dto.AssignmentDtos.ReviewRequestBody;
import com.fairyland.academic.dto.AssignmentDtos.SettingsUpdate;
import com.fairyland.academic.dto.AssignmentDtos.SettingsView;
import com.fairyland.academic.dto.AssignmentDtos.TimetableCell;
import com.fairyland.academic.dto.AssignmentDtos.TimetableSlot;
import com.fairyland.academic.dto.AssignmentDtos.TimetableView;
import com.fairyland.academic.repo.AssignmentSettingsRepository;
import com.fairyland.academic.repo.ClassAssignmentRequestRepository;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.ClassScheduleHistoryRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.SectionSubjectTeacherRepository;
import com.fairyland.academic.repo.StudentAcademicHistoryRepository;
import com.fairyland.academic.repo.StudentAcademicRecordRepository;
import com.fairyland.academic.repo.TeacherSubjectRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.events.DomainEvents.ClassNoticeEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TeacherAssignmentService {
  private final ClassPeriodRepository periods;
  private final ClassScheduleHistoryRepository history;
  private final ClassAssignmentRequestRepository requests;
  private final AssignmentSettingsRepository settingsRepo;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionSubjectTeacherRepository subjectTeachers;
  private final SectionEnrollmentRepository enrollments;
  private final TeacherSubjectRepository teacherSubjects;
  private final StudentAcademicRecordRepository academicRecords;
  private final StudentAcademicHistoryRepository academicHistory;
  private final IdentityClient identity;
  private final EventPublisher events;

  @Autowired
  public TeacherAssignmentService(
      ClassPeriodRepository periods,
      ClassScheduleHistoryRepository history,
      ClassAssignmentRequestRepository requests,
      AssignmentSettingsRepository settingsRepo,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionSubjectTeacherRepository subjectTeachers,
      SectionEnrollmentRepository enrollments,
      TeacherSubjectRepository teacherSubjects,
      StudentAcademicRecordRepository academicRecords,
      StudentAcademicHistoryRepository academicHistory,
      IdentityClient identity,
      EventPublisher events) {
    this.periods = periods;
    this.history = history;
    this.requests = requests;
    this.settingsRepo = settingsRepo;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.subjectTeachers = subjectTeachers;
    this.enrollments = enrollments;
    this.teacherSubjects = teacherSubjects;
    this.academicRecords = academicRecords;
    this.academicHistory = academicHistory;
    this.identity = identity;
    this.events = events;
  }

  public TimetableView timetable(AuthenticatedUser user, String className, String teacherId) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<ClassPeriod> rows = visiblePeriods(user);
    Map<UUID, String> names = teacherNames();
    if (className != null && !className.isBlank()) {
      String needle = className.trim().toLowerCase();
      rows = rows.stream()
          .filter(row -> (row.getClassName() + " " + nullToEmpty(row.getSectionName())).toLowerCase().contains(needle))
          .toList();
    }
    if (teacherId != null && !teacherId.isBlank()) {
      UUID tid = UUID.fromString(teacherId);
      rows = rows.stream().filter(row -> tid.equals(row.getTeacherId())).toList();
    }
    Comparator<ClassPeriod> byTime = Comparator
        .comparing((ClassPeriod row) -> row.getStartTime() == null ? "" : row.getStartTime())
        .thenComparing((ClassPeriod row) -> row.getClassName() == null ? "" : row.getClassName());
    List<AssignmentRow> assignments = rows.stream()
        .sorted(byTime)
        .map(row -> toRow(row, names))
        .toList();
    LinkedHashMap<String, List<ClassPeriod>> byStart = new LinkedHashMap<>();
    for (ClassPeriod row : rows.stream().sorted(byTime).toList()) {
      byStart.computeIfAbsent(row.getStartTime() + "|" + row.getEndTime(), key -> new ArrayList<>()).add(row);
    }
    List<TimetableSlot> slots = new ArrayList<>();
    int index = 1;
    for (Map.Entry<String, List<ClassPeriod>> entry : byStart.entrySet()) {
      String[] times = entry.getKey().split("\\|");
      List<TimetableCell> cells = new ArrayList<>();
      for (String day : ScheduleConflictSupport.WEEK) {
        ClassPeriod match = entry.getValue().stream()
            .filter(row -> ScheduleConflictSupport.parseDays(row.getDays()).contains(day))
            .findFirst()
            .orElse(null);
        if (match == null) {
          cells.add(new TimetableCell(null, null, null, null, null, null, null, null, "EMPTY", false, null));
        } else {
          cells.add(new TimetableCell(
              match.getId(),
              match.getSubjectName(),
              names.getOrDefault(match.getTeacherId(), "Teacher"),
              match.getClassName(),
              match.getSectionName(),
              match.getRoom(),
              match.getStartTime(),
              match.getEndTime(),
              kindOf(match.getSubjectName()),
              false,
              match.getSubjectId()));
        }
      }
      slots.add(new TimetableSlot(String.valueOf(index++), times[0], times[1], cells));
    }
    Set<UUID> teacherIds = rows.stream().map(ClassPeriod::getTeacherId).collect(Collectors.toSet());
    Set<String> rooms = rows.stream().map(ClassPeriod::getRoom).filter(v -> v != null && !v.isBlank()).collect(Collectors.toSet());
    int conflictCount = 0;
    Map<UUID, List<ClassPeriod>> byTeacher = rows.stream().collect(Collectors.groupingBy(ClassPeriod::getTeacherId));
    for (List<ClassPeriod> group : byTeacher.values()) {
      if (ScheduleConflictSupport.hasInternalConflicts(group)) conflictCount++;
    }
    AssignmentStats stats = new AssignmentStats(
        rows.size(),
        teacherIds.size(),
        rooms.size(),
        0,
        conflictCount,
        conflictCount == 0 ? "Published" : "Conflicts");
    return new TimetableView(stats, ScheduleConflictSupport.WEEK, slots, assignments);
  }

  @Transactional
  public AssignResult assign(AuthenticatedUser user, AssignRequest body) {
    AccessGuard.requireAdmin(user);
    requireTeacher(body.teacherId());
    SchoolGradeSubject catalogSubject = resolveCatalogSubject(body.subjectId(), body.className(), body.subjectName());
    String start;
    String end;
    try {
      start = ScheduleConflictSupport.clock(
          body.startTime() == null || body.startTime().isBlank() ? "09:00" : body.startTime());
      end = ScheduleConflictSupport.clock(
          body.endTime() == null || body.endTime().isBlank() ? "10:00" : body.endTime());
    } catch (RuntimeException ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use start and end times like 09:00 and 10:00");
    }
    requireEndAfterStart(start, end);
    String days = ScheduleConflictSupport.normalizeDays(body.days());
    SettingsView settings = settings();
    List<ClassPeriod> teacherPeriods = periods.findByTeacherIdOrderByStartTimeAsc(body.teacherId());
    if (teacherPeriods.size() >= settings.maxClassesPerTeacher()
        && (body.replacePeriodId() == null || !body.confirmReplace())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This teacher already has the maximum number of classes (" + settings.maxClassesPerTeacher() + ")");
    }
    Optional<ClassPeriod> overlap =
        ScheduleConflictSupport.overlapping(teacherPeriods, start, end, days, body.replacePeriodId());
    if (overlap.isPresent()) {
      ClassPeriod existing = overlap.get();
      if (body.replacePeriodId() != null && body.confirmReplace() && existing.getId().equals(body.replacePeriodId())) {
        return rescheduleExistingThenAssign(user, body, existing, start, end, days);
      }
      if (body.otherTeacherId() != null) {
        AssignRequest moved = new AssignRequest(
            body.otherTeacherId(),
            catalogSubject.getSubjectName(),
            body.className(),
            body.sectionName(),
            days,
            start,
            end,
            body.room(),
            null,
            false,
            null,
            null,
            null,
            null,
            catalogSubject.getId());
        return assign(user, moved);
      }
      if (body.rescheduleStart() != null && body.rescheduleEnd() != null) {
        String altStart = ScheduleConflictSupport.clock(body.rescheduleStart());
        String altEnd = ScheduleConflictSupport.clock(body.rescheduleEnd());
        requireEndAfterStart(altStart, altEnd);
        AssignRequest retry = new AssignRequest(
            body.teacherId(),
            catalogSubject.getSubjectName(),
            body.className(),
            body.sectionName(),
            days,
            altStart,
            altEnd,
            body.room(),
            null,
            false,
            null,
            null,
            null,
            null,
            catalogSubject.getId());
        return assign(user, retry);
      }
      Map<UUID, String> names = teacherNames();
      ConflictBlock block = new ConflictBlock(
          existing.getId(),
          names.getOrDefault(existing.getTeacherId(), "Teacher"),
          existing.getClassName(),
          existing.getSubjectName(),
          existing.getStartTime(),
          existing.getEndTime(),
          ScheduleConflictSupport.normalizeDays(existing.getDays()),
          body.className(),
          body.subjectName(),
          start,
          end,
          days);
      return new AssignResult(false, null, block, "Scheduling conflict detected");
    }
    UUID hoursExclude = body.replacePeriodId() != null && body.confirmReplace() ? body.replacePeriodId() : null;
    if (hoursOnDays(teacherPeriods, days, start, end, hoursExclude) > settings.maxHoursPerDay()) {
      throw new ApiException(
          HttpStatus.BAD_REQUEST,
          "This assignment would exceed "
              + settings.maxHoursPerDay()
              + " teaching hours on an overlapping day. Shorten an existing class or raise the hours limit.");
    }
    ClassPeriod saved = savePeriod(
        user,
        body.teacherId(),
        catalogSubject.getId(),
        catalogSubject.getSubjectName(),
        body.className(),
        body.sectionName(),
        start,
        end,
        days,
        body.room(),
        "ACTIVE");
    return new AssignResult(true, toRow(saved, teacherNames()), null, "Assigned");
  }

  @Transactional
  public AssignResult reschedule(AuthenticatedUser user, UUID periodId, RescheduleRequest body) {
    AccessGuard.requireAdmin(user);
    ClassPeriod row = periods.findById(periodId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Assignment not found"));
    String start = ScheduleConflictSupport.clock(body.startTime());
    String end = ScheduleConflictSupport.clock(body.endTime());
    requireEndAfterStart(start, end);
    String days = ScheduleConflictSupport.normalizeDays(body.days() == null ? row.getDays() : body.days());
    Optional<ClassPeriod> overlap =
        ScheduleConflictSupport.overlapping(periods.findByTeacherIdOrderByStartTimeAsc(row.getTeacherId()), start, end, days, row.getId());
    if (overlap.isPresent()) {
      ClassPeriod existing = overlap.get();
      if (!body.confirm()) {
        ConflictBlock block = new ConflictBlock(
            existing.getId(),
            teacherNames().getOrDefault(existing.getTeacherId(), "Teacher"),
            existing.getClassName(),
            existing.getSubjectName(),
            existing.getStartTime(),
            existing.getEndTime(),
            ScheduleConflictSupport.normalizeDays(existing.getDays()),
            row.getClassName(),
            row.getSubjectName(),
            start,
            end,
            days);
        return new AssignResult(false, toRow(row, teacherNames()), block, "New timing still conflicts. Confirm only after choosing a free slot.");
      }
      throw new ApiException(HttpStatus.CONFLICT, "Cannot confirm a reschedule that still overlaps another class");
    }
    if (!body.confirm()) {
      return new AssignResult(true, toRow(row, teacherNames()), null, "Confirm to update this class timing");
    }
    writeHistory(row, "RESCHEDULED", start, end, days, user.id(), "Admin rescheduled after confirmation");
    row.setStartTime(start);
    row.setEndTime(end);
    row.setDays(days);
    if (body.room() != null && !body.room().isBlank()) row.setRoom(body.room().trim());
    ClassPeriod saved = periods.save(row);
    notifyChange(saved, "Class timing updated: " + saved.getSubjectName() + " " + saved.getClassName());
    return new AssignResult(true, toRow(saved, teacherNames()), null, "Timetable updated");
  }

  @Transactional
  public void remove(AuthenticatedUser user, UUID periodId) {
    AccessGuard.requireAdmin(user);
    ClassPeriod row = periods.findById(periodId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Assignment not found"));
    writeHistory(row, "REMOVED", null, null, null, user.id(), "Assignment removed");
    notifyChange(row, "Class cancelled: " + row.getSubjectName() + " " + row.getClassName());
    periods.delete(row);
  }

  public List<ClassScheduleHistory> historyFor(AuthenticatedUser user, UUID periodId) {
    AccessGuard.requireTeacherOrAdmin(user);
    return history.findTop100ByPeriodIdOrderByChangedAtDesc(periodId);
  }

  public List<AvailableClassRow> availableClasses(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    UUID teacherId = user.role().isAdmin() ? null : user.id();
    Set<String> eligibility = new HashSet<>();
    if (teacherId != null) {
      for (TeacherSubject sub : teacherSubjects.findByTeacherIdOrderBySubjectNameAsc(teacherId)) {
        eligibility.add(key(sub.getClassName(), sub.getSubjectName()));
      }
      for (SectionSubjectTeacher link : subjectTeachers.findByTeacherId(teacherId)) {
        if (link.getSubjectId() == null) continue;
        subjects.findById(link.getSubjectId()).ifPresent(sub ->
            classes.findById(sub.getClassId()).ifPresent(grade ->
                eligibility.add(key(grade.getName(), sub.getSubjectName()))));
      }
    }
    Set<String> covered = new HashSet<>();
    for (SectionSubjectTeacher link : subjectTeachers.findAll()) {
      if (link.getSubjectId() == null || link.getSectionId() == null) continue;
      Optional<SchoolGradeSubject> subject = subjects.findById(link.getSubjectId());
      Optional<SchoolGradeSection> section = sections.findById(link.getSectionId());
      if (subject.isPresent() && section.isPresent()) {
        Optional<SchoolGradeClass> grade = classes.findById(subject.get().getClassId());
        grade.ifPresent(g -> covered.add(key(g.getName() + "-" + section.get().getName(), subject.get().getSubjectName())));
      }
    }
    List<AvailableClassRow> rows = new ArrayList<>();
    for (SchoolGradeClass grade : classes.findAllByOrderByAcademicYearDescNameAsc()) {
      List<SchoolGradeSection> gradeSections = sections.findByClassIdOrderByNameAsc(grade.getId());
      for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(grade.getId())) {
        for (SchoolGradeSection section : gradeSections) {
          String coverKey = key(grade.getName() + "-" + section.getName(), subject.getSubjectName());
          if (covered.contains(coverKey)) continue;
          boolean eligible = teacherId == null
              || eligibility.isEmpty()
              || eligibility.contains(key(grade.getName(), subject.getSubjectName()))
              || eligibility.contains(coverKey);
          rows.add(new AvailableClassRow(
              grade.getName(),
              section.getName(),
              subject.getSubjectName(),
              grade.getId(),
              section.getId(),
              subject.getId(),
              "09:00",
              "10:00",
              eligible));
        }
      }
    }
    return rows;
  }

  @Transactional
  public AssignmentRequestView requestAssignment(AuthenticatedUser user, RequestAssignBody body) {
    AccessGuard.requireTeacherOrAdmin(user);
    UUID teacherId = user.role().isAdmin() ? user.id() : user.id();
    if (!user.role().isAdmin()) {
      SettingsView settings = settings();
      if (!settings.allowSelfAssign()) {
        throw new ApiException(HttpStatus.FORBIDDEN, "Self-assignment is turned off. Ask an administrator.");
      }
    }
    String start = ScheduleConflictSupport.clock(body.startTime() == null ? "09:00" : body.startTime());
    String end = ScheduleConflictSupport.clock(body.endTime() == null ? "10:00" : body.endTime());
    requireEndAfterStart(start, end);
    String days = ScheduleConflictSupport.normalizeDays(body.days());
    Optional<ClassPeriod> overlap =
        ScheduleConflictSupport.overlapping(periods.findByTeacherIdOrderByStartTimeAsc(teacherId), start, end, days, null);
    if (overlap.isPresent()) {
      ClassPeriod existing = overlap.get();
      throw new ApiException(
          HttpStatus.CONFLICT,
          "You already teach " + existing.getClassName() + " " + existing.getSubjectName() + " at " + existing.getStartTime());
    }
    SettingsView settings = settings();
    SchoolGradeSubject catalogSubject = resolveCatalogSubject(body.subjectId(), body.className(), body.subjectName());
    if (user.role().isAdmin() || !settings.requireAdminApproval()) {
      ClassPeriod saved = savePeriod(
          user,
          teacherId,
          catalogSubject.getId(),
          catalogSubject.getSubjectName(),
          body.className(),
          body.sectionName(),
          start,
          end,
          days,
          body.room(),
          "ACTIVE");
      ClassAssignmentRequest auto = new ClassAssignmentRequest();
      auto.setTeacherId(teacherId);
      auto.setClassName(body.className());
      auto.setSectionName(body.sectionName());
      auto.setSubjectId(catalogSubject.getId());
      auto.setSubjectName(catalogSubject.getSubjectName());
      auto.setStartTime(start);
      auto.setEndTime(end);
      auto.setDays(days);
      auto.setRoom(body.room());
      auto.setStatus("APPROVED");
      auto.setReviewedAt(Instant.now());
      auto.setReviewerId(user.id());
      auto.setNote("Assigned immediately");
      requests.save(auto);
      return toRequestView(auto, teacherNames());
    }
    ClassAssignmentRequest row = new ClassAssignmentRequest();
    row.setTeacherId(teacherId);
    row.setClassName(body.className());
    row.setSectionName(body.sectionName());
    row.setSubjectId(catalogSubject.getId());
    row.setSubjectName(catalogSubject.getSubjectName());
    row.setStartTime(start);
    row.setEndTime(end);
    row.setDays(days);
    row.setRoom(body.room());
    row.setStatus("PENDING");
    return toRequestView(requests.save(row), teacherNames());
  }

  public List<AssignmentRequestView> listRequests(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    Map<UUID, String> names = teacherNames();
    List<ClassAssignmentRequest> rows = user.role().isAdmin()
        ? requests.findByStatusOrderByRequestedAtDesc("PENDING")
        : requests.findByTeacherIdOrderByRequestedAtDesc(user.id());
    return rows.stream().map(row -> toRequestView(row, names)).toList();
  }

  @Transactional
  public AssignmentRequestView reviewRequest(AuthenticatedUser user, UUID id, ReviewRequestBody body) {
    AccessGuard.requireAdmin(user);
    ClassAssignmentRequest row = requests.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Request not found"));
    if (!"PENDING".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This request was already reviewed");
    }
    boolean approve = "APPROVE".equalsIgnoreCase(body.decision()) || "APPROVED".equalsIgnoreCase(body.decision());
    row.setReviewedAt(Instant.now());
    row.setReviewerId(user.id());
    row.setNote(body.note());
    if (approve) {
      SchoolGradeSubject catalogSubject =
          resolveCatalogSubject(row.getSubjectId(), row.getClassName(), row.getSubjectName());
      savePeriod(
          user,
          row.getTeacherId(),
          catalogSubject.getId(),
          catalogSubject.getSubjectName(),
          row.getClassName(),
          row.getSectionName(),
          row.getStartTime(),
          row.getEndTime(),
          row.getDays(),
          row.getRoom(),
          "ACTIVE");
      row.setStatus("APPROVED");
    } else {
      row.setStatus("REJECTED");
    }
    return toRequestView(requests.save(row), teacherNames());
  }

  @Transactional
  public SettingsView settings() {
    try {
      AssignmentSettings row = settingsRepo.findById(AssignmentSettings.SINGLETON_ID).orElseGet(() -> {
        AssignmentSettings created = new AssignmentSettings();
        created.setId(AssignmentSettings.SINGLETON_ID);
        return settingsRepo.save(created);
      });
      return new SettingsView(
          row.isAllowSelfAssign(),
          row.isRequireAdminApproval(),
          row.getMaxClassesPerTeacher(),
          row.getMaxHoursPerDay());
    } catch (RuntimeException ex) {
      return new SettingsView(true, true, 8, 6);
    }
  }

  @Transactional
  public SettingsView updateSettings(AuthenticatedUser user, SettingsUpdate body) {
    AccessGuard.requireAdmin(user);
    AssignmentSettings row = settingsRepo.findById(AssignmentSettings.SINGLETON_ID).orElseGet(AssignmentSettings::new);
    row.setId(AssignmentSettings.SINGLETON_ID);
    if (body.allowSelfAssign() != null) row.setAllowSelfAssign(body.allowSelfAssign());
    if (body.requireAdminApproval() != null) row.setRequireAdminApproval(body.requireAdminApproval());
    if (body.maxClassesPerTeacher() != null) row.setMaxClassesPerTeacher(Math.max(1, body.maxClassesPerTeacher()));
    if (body.maxHoursPerDay() != null) row.setMaxHoursPerDay(Math.max(1, body.maxHoursPerDay()));
    settingsRepo.save(row);
    return settings();
  }

  public List<PerformanceRow> performance(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    try {
      return performanceRecords(user);
    } catch (RuntimeException ex) {
      return performanceFromEnrollments(user);
    }
  }

  private List<PerformanceRow> performanceRecords(AuthenticatedUser user) {
    Map<UUID, String> studentNames = studentNames();
    if (user.role().isAdmin()) {
      List<PerformanceRow> saved = academicRecords.findAll().stream().map(row -> toPerformance(row, studentNames)).toList();
      if (!saved.isEmpty()) return saved;
      return performanceFromEnrollments(user);
    }
    Map<String, PerformanceRow> rows = new LinkedHashMap<>();
    for (ClassPeriod period : periods.findByTeacherIdOrderByStartTimeAsc(user.id())) {
      for (SectionEnrollment enrollment : enrollmentsForPeriod(period)) {
        String key = enrollment.getStudentUserId() + "|" + period.getSubjectName();
        StudentAcademicRecord record = academicRecords
            .findByStudentUserIdAndTeacherIdAndSubjectName(enrollment.getStudentUserId(), user.id(), period.getSubjectName())
            .orElse(null);
        if (record != null) {
          rows.put(key, toPerformance(record, studentNames));
        } else {
          rows.put(key, new PerformanceRow(
              null,
              enrollment.getStudentUserId(),
              studentNames.getOrDefault(enrollment.getStudentUserId(), "Student"),
              period.getClassName(),
              period.getSectionName(),
              period.getSubjectName(),
              null,
              null,
              100,
              "PENDING",
              "—",
              null,
              null,
              period.getSubjectId()));
        }
      }
    }
    for (StudentAcademicRecord record : academicRecords.findByTeacherIdOrderByClassNameAscSubjectNameAsc(user.id())) {
      rows.putIfAbsent(record.getStudentUserId() + "|" + record.getSubjectName(), toPerformance(record, studentNames));
    }
    return new ArrayList<>(rows.values());
  }

  private List<PerformanceRow> performanceFromEnrollments(AuthenticatedUser user) {
    Map<UUID, String> studentNames = studentNames();
    Map<String, PerformanceRow> rows = new LinkedHashMap<>();
    List<ClassPeriod> teacherPeriods = user.role().isAdmin()
        ? periods.findAll()
        : periods.findByTeacherIdOrderByStartTimeAsc(user.id());
    for (ClassPeriod period : teacherPeriods) {
      for (SectionEnrollment enrollment : enrollmentsForPeriod(period)) {
        String key = enrollment.getStudentUserId() + "|" + period.getSubjectName();
        rows.putIfAbsent(
            key,
            new PerformanceRow(
                null,
                enrollment.getStudentUserId(),
                studentNames.getOrDefault(enrollment.getStudentUserId(), "Student"),
                period.getClassName(),
                period.getSectionName(),
                period.getSubjectName(),
                null,
                null,
                100,
                "PENDING",
                "—",
                null,
                null,
                period.getSubjectId()));
      }
    }
    if (!rows.isEmpty()) return new ArrayList<>(rows.values());
    for (SchoolGradeClass grade : classes.findAll()) {
      for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(grade.getId())) {
        List<SchoolGradeSubject> gradeSubjects = subjects.findByClassIdOrderBySubjectNameAsc(grade.getId());
        for (SectionEnrollment enrollment : enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE")) {
          if (gradeSubjects.isEmpty()) {
            String key = enrollment.getStudentUserId() + "|General";
            rows.putIfAbsent(
                key,
                new PerformanceRow(
                    null,
                    enrollment.getStudentUserId(),
                    studentNames.getOrDefault(enrollment.getStudentUserId(), "Student"),
                    grade.getName(),
                    section.getName(),
                    "General",
                    null,
                    null,
                    100,
                    "PENDING",
                    "—",
                    null,
                    null,
                    null));
            continue;
          }
          for (SchoolGradeSubject subject : gradeSubjects) {
            String key = enrollment.getStudentUserId() + "|" + subject.getSubjectName();
            rows.putIfAbsent(
                key,
                new PerformanceRow(
                    null,
                    enrollment.getStudentUserId(),
                    studentNames.getOrDefault(enrollment.getStudentUserId(), "Student"),
                    grade.getName(),
                    section.getName(),
                    subject.getSubjectName(),
                    null,
                    null,
                    100,
                    "PENDING",
                    "—",
                    null,
                    null,
                    subject.getId()));
          }
        }
      }
    }
    return new ArrayList<>(rows.values());
  }

  public PerformanceDetail performanceDetail(AuthenticatedUser user, UUID studentId, String subjectName) {
    AccessGuard.requireTeacherOrAdmin(user);
    UUID teacherId = user.role().isAdmin() ? null : user.id();
    StudentAcademicRecord record = teacherId == null
        ? academicRecords.findByStudentUserIdOrderByUpdatedAtDesc(studentId).stream()
            .filter(row -> subjectName == null || subjectName.equalsIgnoreCase(row.getSubjectName()))
            .findFirst()
            .orElse(null)
        : academicRecords.findByStudentUserIdAndTeacherIdAndSubjectName(studentId, teacherId, subjectName).orElse(null);
    if (record == null) {
      Map<UUID, String> names = studentNames();
      PerformanceRow summary = new PerformanceRow(
          null,
          studentId,
          names.getOrDefault(studentId, "Student"),
          null,
          null,
          subjectName,
          null,
          null,
          100,
          "PENDING",
          "—",
          null,
          null,
          null);
      return new PerformanceDetail(summary, null, null, null, null, null, null, null, List.of());
    }
    Map<UUID, String> names = teacherNames();
    names.putAll(studentNames());
    List<HistoryRow> historyRows = academicHistory.findTop50ByRecordIdOrderByCreatedAtDesc(record.getId()).stream()
        .map(row -> new HistoryRow(
            row.getId(),
            row.getFieldName(),
            row.getPreviousValue(),
            row.getNewValue(),
            names.getOrDefault(row.getTeacherId(), "Teacher"),
            row.getCreatedAt()))
        .toList();
    return new PerformanceDetail(
        toPerformance(record, studentNames()),
        record.getReadingSkill(),
        record.getWritingSkill(),
        record.getCommunicationSkill(),
        record.getParticipation(),
        record.getBehaviour(),
        record.getImprovementAreas(),
        record.getRecommendedActivities(),
        historyRows);
  }

  @Transactional
  public PerformanceRow updatePerformance(AuthenticatedUser user, PerformanceUpdate body) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolGradeSubject catalogSubject = resolveCatalogSubject(body.subjectId(), body.className(), body.subjectName());
    String subjectName = catalogSubject.getSubjectName();
    UUID catalogSubjectId = catalogSubject.getId();
    UUID teacherId = user.id();
    if (!user.role().isAdmin()) {
      boolean assigned = periods.findByTeacherIdOrderByStartTimeAsc(teacherId).stream()
          .anyMatch(row -> (catalogSubjectId.equals(row.getSubjectId())
                  || subjectName.equalsIgnoreCase(row.getSubjectName()))
              && row.getClassName().toLowerCase().contains(body.className().trim().toLowerCase()));
      if (!assigned) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You can only update students in your assigned classes");
      }
    }
    StudentAcademicRecord record;
    if (user.role().isAdmin()) {
      record = academicRecords.findByStudentUserIdOrderByUpdatedAtDesc(body.studentUserId()).stream()
          .filter(row -> catalogSubjectId.equals(row.getSubjectId())
              || subjectName.equalsIgnoreCase(row.getSubjectName()))
          .findFirst()
          .orElseGet(StudentAcademicRecord::new);
      if (record.getTeacherId() != null) {
        teacherId = record.getTeacherId();
      } else {
        UUID assigned = assignedTeacherId(body.className(), subjectName);
        if (assigned != null) teacherId = assigned;
      }
    } else {
      final UUID activeTeacherId = teacherId;
      record = academicRecords
          .findByStudentUserIdAndTeacherIdAndSubjectId(body.studentUserId(), activeTeacherId, catalogSubjectId)
          .or(() -> academicRecords.findByStudentUserIdAndTeacherIdAndSubjectName(
              body.studentUserId(), activeTeacherId, subjectName))
          .orElseGet(StudentAcademicRecord::new);
    }
    record.setStudentUserId(body.studentUserId());
    record.setTeacherId(teacherId);
    record.setClassName(body.className());
    record.setSectionName(body.sectionName());
    record.setSubjectId(catalogSubjectId);
    record.setSubjectName(subjectName);
    audit(record, teacherId, "attendancePercent", str(record.getAttendancePercent()), str(body.attendancePercent()));
    audit(record, teacherId, "testMarks", str(record.getTestMarks()), str(body.testMarks()));
    audit(record, teacherId, "homeworkStatus", record.getHomeworkStatus(), body.homeworkStatus());
    audit(record, teacherId, "performanceBand", record.getPerformanceBand(), body.performanceBand());
    audit(record, teacherId, "remarks", record.getRemarks(), body.remarks());
    audit(record, teacherId, "improvementAreas", record.getImprovementAreas(), body.improvementAreas());
    if (body.attendancePercent() != null) record.setAttendancePercent(body.attendancePercent());
    if (body.testMarks() != null) record.setTestMarks(body.testMarks());
    if (body.testMax() != null) record.setTestMax(body.testMax());
    if (body.homeworkStatus() != null) record.setHomeworkStatus(body.homeworkStatus());
    if (body.performanceBand() != null) record.setPerformanceBand(body.performanceBand());
    if (body.readingSkill() != null) record.setReadingSkill(body.readingSkill());
    if (body.writingSkill() != null) record.setWritingSkill(body.writingSkill());
    if (body.communicationSkill() != null) record.setCommunicationSkill(body.communicationSkill());
    if (body.participation() != null) record.setParticipation(body.participation());
    if (body.behaviour() != null) record.setBehaviour(body.behaviour());
    if (body.remarks() != null) record.setRemarks(body.remarks());
    if (body.improvementAreas() != null) record.setImprovementAreas(body.improvementAreas());
    if (body.recommendedActivities() != null) record.setRecommendedActivities(body.recommendedActivities());
    if (record.getPerformanceBand() == null || record.getPerformanceBand().isBlank()) {
      record.setPerformanceBand(bandFromMarks(record.getTestMarks(), record.getTestMax()));
    }
    return toPerformance(academicRecords.save(record), studentNames());
  }

  private AssignResult rescheduleExistingThenAssign(
      AuthenticatedUser user, AssignRequest body, ClassPeriod existing, String start, String end, String days) {
    if (body.rescheduleStart() == null || body.rescheduleEnd() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a new time for the existing class before replacing it");
    }
    String existingStart = ScheduleConflictSupport.clock(body.rescheduleStart());
    String existingEnd = ScheduleConflictSupport.clock(body.rescheduleEnd());
    requireEndAfterStart(existingStart, existingEnd);
    String existingDays = ScheduleConflictSupport.normalizeDays(body.rescheduleDays() == null ? existing.getDays() : body.rescheduleDays());
    Optional<ClassPeriod> nextConflict = ScheduleConflictSupport.overlapping(
        periods.findByTeacherIdOrderByStartTimeAsc(existing.getTeacherId()),
        existingStart,
        existingEnd,
        existingDays,
        existing.getId());
    if (nextConflict.isPresent()) {
      ClassPeriod blocked = nextConflict.get();
      throw new ApiException(
          HttpStatus.CONFLICT,
          "The new time for the previous class still overlaps " + blocked.getClassName() + " " + blocked.getSubjectName());
    }
    writeHistory(existing, "RESCHEDULED", existingStart, existingEnd, existingDays, user.id(), "Moved to free the slot");
    existing.setStartTime(existingStart);
    existing.setEndTime(existingEnd);
    existing.setDays(existingDays);
    periods.save(existing);
    notifyChange(existing, "Class rescheduled: " + existing.getSubjectName() + " " + existing.getClassName());
    SchoolGradeSubject catalogSubject = resolveCatalogSubject(body.subjectId(), body.className(), body.subjectName());
    ClassPeriod saved = savePeriod(
        user,
        body.teacherId(),
        catalogSubject.getId(),
        catalogSubject.getSubjectName(),
        body.className(),
        body.sectionName(),
        start,
        end,
        days,
        body.room(),
        "ACTIVE");
    return new AssignResult(true, toRow(saved, teacherNames()), null, "Previous class moved and new class assigned");
  }

  private ClassPeriod savePeriod(
      AuthenticatedUser user,
      UUID teacherId,
      UUID subjectId,
      String subjectName,
      String className,
      String sectionName,
      String start,
      String end,
      String days,
      String room,
      String status) {
    ClassPeriod row = new ClassPeriod();
    row.setTeacherId(teacherId);
    row.setSubjectId(subjectId);
    row.setSubjectName(subjectName.trim());
    row.setClassName(className.trim());
    row.setSectionName(sectionName == null || sectionName.isBlank() ? null : sectionName.trim());
    row.setStartTime(start);
    row.setEndTime(end);
    row.setDays(days);
    row.setRoom(room == null || room.isBlank() ? null : room.trim());
    row.setStatus(status);
    ClassPeriod saved = periods.save(row);
    writeHistory(saved, "CREATED", start, end, days, user.id(), "Assignment created");
    notifyChange(saved, "New class assigned: " + saved.getSubjectName() + " " + saved.getClassName());
    return saved;
  }

  private void writeHistory(
      ClassPeriod row, String action, String newStart, String newEnd, String newDays, UUID changedBy, String note) {
    ClassScheduleHistory item = new ClassScheduleHistory();
    item.setPeriodId(row.getId());
    item.setTeacherId(row.getTeacherId());
    item.setAction(action);
    item.setClassName(row.getClassName());
    item.setSubjectId(row.getSubjectId());
    item.setSubjectName(row.getSubjectName());
    item.setPreviousStart(row.getStartTime());
    item.setPreviousEnd(row.getEndTime());
    item.setPreviousDays(row.getDays());
    item.setNewStart(newStart);
    item.setNewEnd(newEnd);
    item.setNewDays(newDays);
    item.setChangedBy(changedBy);
    item.setNote(note);
    try {
      history.save(item);
    } catch (RuntimeException ignored) {
    }
  }

  private void notifyChange(ClassPeriod row, String title) {
    List<UUID> recipients = new ArrayList<>();
    recipients.add(row.getTeacherId());
    for (SectionEnrollment enrollment : enrollmentsForPeriod(row)) {
      recipients.add(enrollment.getStudentUserId());
    }
    try {
      events.publish(
          "class.scheduled",
          new ClassNoticeEvent(
              row.getId(),
              row.getId(),
              row.getClassName(),
              title,
              Instant.now(),
              recipients));
    } catch (Exception ignored) {
    }
  }

  private List<SectionEnrollment> enrollmentsForPeriod(ClassPeriod period) {
    List<SectionEnrollment> result = new ArrayList<>();
    for (SchoolGradeClass grade : classes.findAll()) {
      if (!period.getClassName().toLowerCase().startsWith(grade.getName().toLowerCase())
          && !period.getClassName().equalsIgnoreCase(grade.getName())) {
        continue;
      }
      for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(grade.getId())) {
        if (period.getSectionName() != null
            && !period.getSectionName().isBlank()
            && !period.getSectionName().equalsIgnoreCase(section.getName())
            && !period.getClassName().toLowerCase().endsWith("-" + section.getName().toLowerCase())) {
          continue;
        }
        result.addAll(enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE"));
      }
    }
    return result;
  }

  private List<ClassPeriod> visiblePeriods(AuthenticatedUser user) {
    if (user.role().isAdmin()) return periods.findAll();
    return periods.findByTeacherIdOrderByStartTimeAsc(user.id());
  }

  private AssignmentRow toRow(ClassPeriod row, Map<UUID, String> names) {
    int duration = 0;
    try {
      duration = ScheduleConflictSupport.durationMinutes(row.getStartTime(), row.getEndTime());
    } catch (Exception ignored) {
    }
    return new AssignmentRow(
        row.getId(),
        row.getTeacherId(),
        names.getOrDefault(row.getTeacherId(), "Teacher"),
        row.getSubjectName(),
        row.getClassName(),
        row.getSectionName(),
        ScheduleConflictSupport.normalizeDays(row.getDays()),
        row.getStartTime(),
        row.getEndTime(),
        duration,
        row.getRoom(),
        row.getStatus() == null || row.getStatus().isBlank() ? "ACTIVE" : row.getStatus(),
        row.getSubjectId());
  }

  private AssignmentRequestView toRequestView(ClassAssignmentRequest row, Map<UUID, String> names) {
    return new AssignmentRequestView(
        row.getId(),
        row.getTeacherId(),
        names.getOrDefault(row.getTeacherId(), "Teacher"),
        row.getClassName(),
        row.getSectionName(),
        row.getSubjectName(),
        row.getStartTime(),
        row.getEndTime(),
        row.getDays(),
        row.getStatus(),
        row.getRequestedAt(),
        row.getNote());
  }

  private PerformanceRow toPerformance(StudentAcademicRecord row, Map<UUID, String> names) {
    return new PerformanceRow(
        row.getId(),
        row.getStudentUserId(),
        names.getOrDefault(row.getStudentUserId(), "Student"),
        row.getClassName(),
        row.getSectionName(),
        row.getSubjectName(),
        row.getAttendancePercent(),
        row.getTestMarks(),
        row.getTestMax() == null ? 100 : row.getTestMax(),
        row.getHomeworkStatus() == null ? "PENDING" : row.getHomeworkStatus(),
        row.getPerformanceBand() == null ? "—" : row.getPerformanceBand(),
        row.getRemarks(),
        row.getUpdatedAt(),
        row.getSubjectId());
  }

  private SchoolGradeSubject resolveCatalogSubject(UUID subjectId, String className, String subjectName) {
    if (subjectId != null) {
      return subjects.findById(subjectId)
          .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    }
    if (subjectName == null || subjectName.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Subject is required (subjectId or subjectName)");
    }
  if (className == null || className.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Class is required to resolve the subject");
    }
    String needle = className.trim().toLowerCase();
    SchoolGradeClass grade = classes.findAll().stream()
        .filter(row -> row.getName() != null && row.getName().trim().toLowerCase().equals(needle))
        .findFirst()
        .orElseGet(() -> classes.findAll().stream()
            .filter(row -> row.getName() != null && row.getName().toLowerCase().contains(needle))
            .findFirst()
            .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Program not found in catalog")));
    return subjects.findByClassIdAndSubjectNameIgnoreCase(grade.getId(), subjectName.trim())
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Subject not found for this program"));
  }

  private void audit(StudentAcademicRecord record, UUID teacherId, String field, String previous, String next) {
    if (record.getId() == null) return;
    if (previous == null && next == null) return;
    if (previous != null && previous.equals(next)) return;
    if (next == null) return;
    StudentAcademicHistory item = new StudentAcademicHistory();
    item.setRecordId(record.getId());
    item.setTeacherId(teacherId);
    item.setFieldName(field);
    item.setPreviousValue(previous);
    item.setNewValue(next);
    academicHistory.save(item);
  }

  private double hoursOnDays(List<ClassPeriod> teacherPeriods, String days, String start, String end, UUID exclude) {
    double extra = ScheduleConflictSupport.durationMinutes(start, end) / 60.0;
    double max = extra;
    for (String day : ScheduleConflictSupport.parseDays(days)) {
      double total = extra;
      for (ClassPeriod row : teacherPeriods) {
        if (exclude != null && exclude.equals(row.getId())) continue;
        if (!ScheduleConflictSupport.parseDays(row.getDays()).contains(day)) continue;
        total += ScheduleConflictSupport.durationMinutes(row.getStartTime(), row.getEndTime()) / 60.0;
      }
      max = Math.max(max, total);
    }
    return max;
  }

  private void requireEndAfterStart(String start, String end) {
    if (!LocalTime.parse(end, ScheduleConflictSupport.CLOCK).isAfter(LocalTime.parse(start, ScheduleConflictSupport.CLOCK))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End time must be after the start time");
    }
  }

  private void requireTeacher(UUID teacherId) {
    boolean ok = identity.byRole(Role.TEACHER).stream().anyMatch(user -> user.id().equals(teacherId));
    if (!ok) throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid teacher account");
  }

  private UUID assignedTeacherId(String className, String subjectName) {
    if (className == null || subjectName == null) return null;
    String classNeedle = className.trim().toLowerCase();
    String subjectNeedle = subjectName.trim().toLowerCase();
    return periods.findAll().stream()
        .filter(row -> row.getSubjectName() != null && row.getSubjectName().toLowerCase().equals(subjectNeedle))
        .filter(row -> row.getClassName() != null && row.getClassName().toLowerCase().contains(classNeedle))
        .map(ClassPeriod::getTeacherId)
        .findFirst()
        .orElse(null);
  }

  private Map<UUID, String> teacherNames() {
    return namesFor(Role.TEACHER);
  }

  private Map<UUID, String> studentNames() {
    return namesFor(Role.STUDENT);
  }

  private Map<UUID, String> namesFor(Role role) {
    Map<UUID, String> names = new HashMap<>();
    try {
      List<UserInfo> users = identity.byRole(role);
      if (users == null) return names;
      for (UserInfo user : users) {
        names.put(user.id(), user.fullName() == null || user.fullName().isBlank() ? user.email() : user.fullName());
      }
    } catch (RuntimeException ignored) {
    }
    return names;
  }

  private static String kindOf(String subject) {
    String value = subject == null ? "" : subject.toLowerCase();
    if (value.contains("lab") || value.contains("computer") || value.contains("physics") || value.contains("chemistry") || value.contains("biology")) {
      return "LAB";
    }
    if (value.contains("pt") || value.contains("physical") || value.contains("art") || value.contains("music")) {
      return "ACTIVITY";
    }
    if (value.contains("library") || value.contains("break")) {
      return "BREAK";
    }
    return "LECTURE";
  }

  private static String key(String className, String subject) {
    return (className + "|" + subject).toLowerCase();
  }

  private static String nullToEmpty(String value) {
    return value == null ? "" : value;
  }

  private static String str(Object value) {
    return value == null ? null : String.valueOf(value);
  }

  private static String bandFromMarks(Integer marks, Integer max) {
    if (marks == null || max == null || max == 0) return "—";
    int pct = (int) Math.round(marks * 100.0 / max);
    if (pct >= 90) return "Excellent";
    if (pct >= 75) return "Good";
    if (pct >= 50) return "Average";
    return "Needs improvement";
  }
}
