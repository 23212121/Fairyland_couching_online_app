package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.HrmAttendance;
import com.fairyland.academic.domain.SchoolExtraClass;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.StaffAttendance;
import com.fairyland.academic.dto.SchoolDtos.TeacherDashboard;
import com.fairyland.academic.dto.SchoolDtos.TeacherSectionStudentBar;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.HrmAttendanceRepository;
import com.fairyland.academic.repo.SchoolExtraClassRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.StaffAttendanceRepository;
import com.fairyland.academic.service.ClassCatalogService.TeacherAssignmentScope;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class TeacherDashboardService {
  private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm");

  private final ClassCatalogService catalog;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeClassRepository classes;
  private final SectionEnrollmentRepository enrollments;
  private final StaffAttendanceRepository attendance;
  private final HrmAttendanceRepository hrmAttendance;
  private final ClassPeriodRepository periods;
  private final SchoolExtraClassRepository extraClasses;

  public TeacherDashboardService(
      ClassCatalogService catalog,
      SchoolGradeSectionRepository sections,
      SchoolGradeClassRepository classes,
      SectionEnrollmentRepository enrollments,
      StaffAttendanceRepository attendance,
      HrmAttendanceRepository hrmAttendance,
      ClassPeriodRepository periods,
      SchoolExtraClassRepository extraClasses) {
    this.catalog = catalog;
    this.sections = sections;
    this.classes = classes;
    this.enrollments = enrollments;
    this.attendance = attendance;
    this.hrmAttendance = hrmAttendance;
    this.periods = periods;
    this.extraClasses = extraClasses;
  }

  public TeacherDashboard build(AuthenticatedUser user, LocalDate day) {
    if (user.role().isAdmin()) {
      return null;
    }
    TeacherAssignmentScope scope = catalog.assignmentScope(user);
    Set<UUID> studentIds = catalog.assignedStudentUserIds(user);
    if (studentIds == null) {
      studentIds = Set.of();
    }
    List<TeacherSectionStudentBar> sectionBars = sectionBars(scope);
    int totalStudents = studentIds.size();
    AttendanceCounts att = studentAttendance(day, studentIds);
    ClockHours clock = clockHours(user.id(), day);
    List<ClassPeriod> slots = periods.findByTeacherIdOrderByStartTimeAsc(user.id());
    int classMinutes = slots.stream().mapToInt(this::periodMinutes).sum();
    ExtraClassStatus extra = extraStatus(user.id(), day);
    return new TeacherDashboard(
        totalStudents,
        att.present,
        att.absent,
        att.pending,
        att.presentPercent,
        clock.minutes,
        formatHours(clock.minutes),
        clock.inLabel,
        clock.outLabel,
        clock.clockedIn,
        slots.size(),
        classMinutes,
        formatHours(classMinutes),
        extra.assigned,
        extra.count,
        extra.label,
        sectionBars);
  }

  private List<TeacherSectionStudentBar> sectionBars(TeacherAssignmentScope scope) {
    List<TeacherSectionStudentBar> bars = new ArrayList<>();
    for (UUID sectionId : scope.sectionIds()) {
      Optional<SchoolGradeSection> section = sections.findById(sectionId);
      if (section.isEmpty()) {
        continue;
      }
      SchoolGradeSection row = section.get();
      String className = classes.findById(row.getClassId()).map(SchoolGradeClass::getName).orElse("Class");
      int count = (int) enrollments.countBySectionIdAndStatus(row.getId(), "ACTIVE");
      bars.add(new TeacherSectionStudentBar(className, row.getName(), count));
    }
    bars.sort(Comparator
        .comparing(TeacherSectionStudentBar::className, String.CASE_INSENSITIVE_ORDER)
        .thenComparing(TeacherSectionStudentBar::sectionName, String.CASE_INSENSITIVE_ORDER));
    return bars;
  }

  private AttendanceCounts studentAttendance(LocalDate day, Set<UUID> studentIds) {
    int total = studentIds.size();
    if (total == 0) {
      return new AttendanceCounts(0, 0, 0, 0);
    }
    List<StaffAttendance> today = attendance.findByDay(day).stream()
        .filter(row -> studentIds.contains(row.getPersonId()))
        .toList();
    int present = (int) today.stream().filter(StaffAttendance::isPresent).count();
    int absent = (int) today.stream().filter(row -> !row.isPresent()).count();
    int pending = Math.max(0, total - today.size());
    int percent = (int) Math.round(100.0 * present / total);
    return new AttendanceCounts(present, absent, pending, percent);
  }

  private ClockHours clockHours(UUID teacherId, LocalDate day) {
    Optional<HrmAttendance> row = hrmAttendance.findByPersonIdAndDay(teacherId, day);
    if (row.isEmpty() || row.get().getInTime() == null) {
      return new ClockHours(0, "—", "—", false);
    }
    HrmAttendance punch = row.get();
    LocalTime end = punch.getOutTime();
    if (end == null && LocalDate.now().equals(day)) {
      end = LocalTime.now().withNano(0);
    }
    int minutes = 0;
    if (end != null) {
      minutes = (int) Math.max(0, Duration.between(punch.getInTime(), end).toMinutes());
    }
    return new ClockHours(
        minutes,
        punch.getInTime().format(CLOCK),
        punch.getOutTime() == null ? "On duty" : punch.getOutTime().format(CLOCK),
        true);
  }

  private ExtraClassStatus extraStatus(UUID teacherId, LocalDate day) {
    List<SchoolExtraClass> rows = extraClasses.findByTeacherIdOrderBySessionDateDescStartTimeAsc(teacherId)
        .stream()
        .filter(row -> row.getStatus() == null || !"CANCELLED".equalsIgnoreCase(row.getStatus()))
        .toList();
    List<SchoolExtraClass> active = rows.stream()
        .filter(row -> !row.getSessionDate().isBefore(day))
        .sorted(Comparator.comparing(SchoolExtraClass::getSessionDate).thenComparing(SchoolExtraClass::getStartTime))
        .toList();
    if (active.isEmpty()) {
      return new ExtraClassStatus(false, 0, "Not assigned");
    }
    SchoolExtraClass next = active.get(0);
    String className = classes.findById(next.getClassId()).map(SchoolGradeClass::getName).orElse("Class");
    String when = next.getSessionDate().equals(day) ? "Today" : next.getSessionDate().toString();
    String purpose = next.getPurpose() == null ? "Extra class" : next.getPurpose().replace('_', ' ');
    String label = when + " · " + className + " · " + purpose + " " + next.getStartTime() + "–" + next.getEndTime();
    return new ExtraClassStatus(true, active.size(), label);
  }

  private int periodMinutes(ClassPeriod row) {
    try {
      LocalTime start = LocalTime.parse(row.getStartTime(), CLOCK);
      LocalTime end = LocalTime.parse(row.getEndTime(), CLOCK);
      return (int) Math.max(0, Duration.between(start, end).toMinutes());
    } catch (RuntimeException ex) {
      return 0;
    }
  }

  private static String formatHours(int minutes) {
    if (minutes <= 0) {
      return "0h 00m";
    }
    return (minutes / 60) + "h " + String.format("%02d", minutes % 60) + "m";
  }

  private record AttendanceCounts(int present, int absent, int pending, int presentPercent) {}

  private record ClockHours(int minutes, String inLabel, String outLabel, boolean clockedIn) {}

  private record ExtraClassStatus(boolean assigned, int count, String label) {}
}
