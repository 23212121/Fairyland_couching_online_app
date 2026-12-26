package com.fairyland.academic.service;

import com.fairyland.academic.config.ModuleQueryProperties;
import com.fairyland.academic.dto.SchoolOpsDtos.EventView;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkView;
import com.fairyland.academic.dto.SchoolStudentDtos.ActivityItem;
import com.fairyland.academic.dto.SchoolStudentDtos.AttendanceDay;
import com.fairyland.academic.dto.SchoolStudentDtos.CalendarItem;
import com.fairyland.academic.dto.SchoolStudentDtos.ClassInfo;
import com.fairyland.academic.dto.SchoolStudentDtos.EventLite;
import com.fairyland.academic.dto.SchoolStudentDtos.FeeRow;
import com.fairyland.academic.dto.SchoolStudentDtos.FeeSummary;
import com.fairyland.academic.dto.SchoolStudentDtos.HomeworkLite;
import com.fairyland.academic.dto.SchoolStudentDtos.LeaveRow;
import com.fairyland.academic.dto.SchoolStudentDtos.NoticeItem;
import com.fairyland.academic.dto.SchoolStudentDtos.PeriodRow;
import com.fairyland.academic.dto.SchoolStudentDtos.PortalView;
import com.fairyland.academic.dto.SchoolStudentDtos.SubjectInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;

@Service
public class SchoolStudentPortalService {
  private static final ZoneId ZONE = ZoneId.of("Asia/Kolkata");
  private final NamedParameterJdbcTemplate jdbc;
  private final ModuleQueryProperties queries;
  private final SchoolOpsService schoolOps;
  private final SchoolStudentNoticeService notices;

  public SchoolStudentPortalService(
      NamedParameterJdbcTemplate jdbc,
      ModuleQueryProperties queries,
      SchoolOpsService schoolOps,
      SchoolStudentNoticeService notices) {
    this.jdbc = jdbc;
    this.queries = queries;
    this.schoolOps = schoolOps;
    this.notices = notices;
  }

  public PortalView portal(AuthenticatedUser user) {
    AccessGuard.requireSchoolStudent(user);
    UUID studentId = user.id();
    ClassInfo classInfo = loadClass(studentId);
    List<SubjectInfo> subjects = classInfo == null ? List.of() : loadSubjects(classInfo.classId());
    List<AttendanceDay> attendance = loadAttendance(studentId);
    List<FeeRow> fees = loadFees(studentId);
    List<PeriodRow> timetable = classInfo == null
        ? List.of()
        : loadTimetable(classInfo.className(), classInfo.sectionName());
    List<HomeworkLite> homework = loadHomework(user);
    List<EventView> rawEvents = loadEvents(user);
    List<EventLite> events = rawEvents.stream()
        .filter(item -> !"EXAM".equalsIgnoreCase(item.eventType()))
        .map(this::toEvent)
        .toList();
    List<EventLite> exams = rawEvents.stream()
        .filter(item -> "EXAM".equalsIgnoreCase(item.eventType()))
        .map(this::toEvent)
        .toList();
    List<NoticeItem> noticeItems = notices.list(user);
    List<LeaveRow> leave = notices.leaveList(user);
    int homeworkOpen = (int) homework.stream()
        .filter(row -> "PENDING".equalsIgnoreCase(row.myStatus()) || "OPEN".equalsIgnoreCase(row.status()))
        .count();
    int present = (int) attendance.stream().filter(AttendanceDay::present).count();
    int absent = attendance.size() - present;
    int percent = attendance.isEmpty() ? 0 : (int) Math.round(present * 100.0 / attendance.size());
    String todayAttendance = attendance.stream()
        .filter(row -> LocalDate.now(ZONE).equals(row.day()))
        .map(AttendanceDay::status)
        .findFirst()
        .orElse("NOT_MARKED");
    PeriodRow current = currentPeriod(timetable);
    PeriodRow next = nextPeriod(timetable, current);
    List<ActivityItem> activities = buildActivities(homework, exams, events, attendance, fees, leave, noticeItems, timetable);
    List<CalendarItem> calendar = buildCalendar(homework, exams, events, fees, leave, timetable);
    return new PortalView(
        user.fullName(),
        classInfo,
        subjects,
        attendance,
        fees,
        timetable,
        homeworkOpen,
        present,
        absent,
        percent,
        todayAttendance,
        next,
        current,
        homework,
        events,
        exams,
        activities,
        noticeItems,
        leave,
        calendar,
        feeSummary(fees),
        (int) notices.unread(studentId));
  }

  public List<ActivityItem> activities(AuthenticatedUser user, String category, String status) {
    PortalView view = portal(user);
    return view.activities().stream()
        .filter(item -> category == null || category.isBlank() || "ALL".equalsIgnoreCase(category)
            || category.equalsIgnoreCase(item.category()))
        .filter(item -> status == null || status.isBlank() || "ALL".equalsIgnoreCase(status)
            || status.equalsIgnoreCase(item.status()))
        .toList();
  }

  public List<CalendarItem> calendar(AuthenticatedUser user) {
    return portal(user).calendar();
  }

  private List<HomeworkLite> loadHomework(AuthenticatedUser user) {
    try {
      return schoolOps.listHomework(user).stream()
          .map(row -> new HomeworkLite(
              row.id(),
              row.title(),
              row.subjectName(),
              row.teacherName(),
              row.dueAt(),
              row.status(),
              row.myStatus(),
              row.myMarks(),
              row.myRemarks(),
              row.instructions()))
          .toList();
    } catch (RuntimeException ex) {
      return List.of();
    }
  }

  private List<EventView> loadEvents(AuthenticatedUser user) {
    try {
      return schoolOps.listEvents(user, LocalDate.now(ZONE).minusMonths(1), LocalDate.now(ZONE).plusMonths(6));
    } catch (RuntimeException ex) {
      return List.of();
    }
  }

  private EventLite toEvent(EventView item) {
    return new EventLite(item.id(), item.title(), item.eventDate(), item.eventType(), item.description());
  }

  private ClassInfo loadClass(UUID studentId) {
    String sql = queries.school("portal-class");
    if (sql.isBlank()) {
      return null;
    }
    List<ClassInfo> rows = jdbc.query(
        sql,
        new MapSqlParameterSource("studentId", studentId),
        (rs, i) -> new ClassInfo(
            rs.getObject("class_id", UUID.class),
            rs.getString("class_name"),
            rs.getString("academic_year"),
            rs.getObject("section_id", UUID.class),
            rs.getString("section_name"),
            rs.getString("room")));
    return rows.isEmpty() ? null : rows.get(0);
  }

  private List<SubjectInfo> loadSubjects(UUID classId) {
    String sql = queries.school("portal-subjects");
    if (sql.isBlank() || classId == null) {
      return List.of();
    }
    return jdbc.query(
        sql,
        new MapSqlParameterSource("classId", classId),
        (rs, i) -> new SubjectInfo(
            rs.getObject("id", UUID.class),
            rs.getString("subject_name"),
            rs.getString("subject_code"),
            rs.getString("public_id"),
            (Integer) rs.getObject("weekly_periods")));
  }

  private List<AttendanceDay> loadAttendance(UUID studentId) {
    String sql = queries.school("portal-attendance");
    if (sql.isBlank()) {
      return List.of();
    }
    return jdbc.query(
        sql,
        new MapSqlParameterSource("studentId", studentId),
        (rs, i) -> {
          boolean present = rs.getBoolean("present");
          return new AttendanceDay(
              rs.getObject("day", LocalDate.class),
              present,
              present ? "PRESENT" : "ABSENT");
        });
  }

  private List<FeeRow> loadFees(UUID studentId) {
    String sql = queries.school("portal-fees");
    if (sql.isBlank()) {
      return List.of();
    }
    return jdbc.query(
        sql,
        new MapSqlParameterSource("studentId", studentId),
        (rs, i) -> new FeeRow(
            rs.getString("month"),
            rs.getObject("amount", BigDecimal.class),
            rs.getBoolean("paid")));
  }

  private List<PeriodRow> loadTimetable(String className, String sectionName) {
    String sql = queries.school("portal-timetable");
    if (sql.isBlank() || className == null || className.isBlank()) {
      return List.of();
    }
    return jdbc.query(
        sql,
        new MapSqlParameterSource()
            .addValue("className", className)
            .addValue("sectionName", sectionName == null ? "" : sectionName),
        (rs, i) -> new PeriodRow(
            rs.getObject("id", UUID.class),
            rs.getString("subject_name"),
            rs.getString("class_name"),
            rs.getString("section_name"),
            rs.getString("start_time"),
            rs.getString("end_time"),
            rs.getString("days"),
            rs.getString("room"),
            rs.getString("teacher_name"),
            rs.getObject("teacher_id", UUID.class),
            rs.getString("status")));
  }

  private FeeSummary feeSummary(List<FeeRow> fees) {
    BigDecimal total = BigDecimal.ZERO;
    BigDecimal paid = BigDecimal.ZERO;
    String nextDue = null;
    for (FeeRow row : fees) {
      BigDecimal amount = row.amount() == null ? BigDecimal.ZERO : row.amount();
      total = total.add(amount);
      if (row.paid()) {
        paid = paid.add(amount);
      } else if (nextDue == null) {
        nextDue = row.month();
      }
    }
    return new FeeSummary(total, paid, total.subtract(paid), nextDue);
  }

  private PeriodRow currentPeriod(List<PeriodRow> timetable) {
    LocalTime now = LocalTime.now(ZONE);
    String today = dayCode(LocalDate.now(ZONE).getDayOfWeek());
    for (PeriodRow row : timetable) {
      if (!onDay(row.days(), today)) {
        continue;
      }
      LocalTime start = parseTime(row.startTime());
      LocalTime end = parseTime(row.endTime());
      if (start != null && end != null && !now.isBefore(start) && !now.isAfter(end)) {
        return row;
      }
    }
    return null;
  }

  private PeriodRow nextPeriod(List<PeriodRow> timetable, PeriodRow current) {
    LocalTime now = LocalTime.now(ZONE);
    String today = dayCode(LocalDate.now(ZONE).getDayOfWeek());
    return timetable.stream()
        .filter(row -> onDay(row.days(), today))
        .filter(row -> current == null || row != current)
        .filter(row -> {
          LocalTime start = parseTime(row.startTime());
          return start != null && start.isAfter(now);
        })
        .min(Comparator.comparing(PeriodRow::startTime, Comparator.nullsLast(String::compareTo)))
        .orElse(null);
  }

  private List<ActivityItem> buildActivities(
      List<HomeworkLite> homework,
      List<EventLite> exams,
      List<EventLite> events,
      List<AttendanceDay> attendance,
      List<FeeRow> fees,
      List<LeaveRow> leave,
      List<NoticeItem> notices,
      List<PeriodRow> timetable) {
    List<ActivityItem> rows = new ArrayList<>();
    for (HomeworkLite item : homework) {
      LocalDate due = item.dueAt() == null ? null : LocalDate.ofInstant(item.dueAt(), ZONE);
      rows.add(new ActivityItem(
          item.id().toString(),
          "HOMEWORK",
          item.title(),
          (item.subjectName() == null || item.subjectName().isBlank() ? "Homework" : item.subjectName())
              + (item.teacherName() == null ? "" : " · " + item.teacherName()),
          homeworkStatus(item, due),
          due,
          item.dueAt(),
          "/school/student/homework"));
    }
    for (EventLite item : exams) {
      rows.add(new ActivityItem(
          item.id().toString(),
          "EXAMINATION",
          item.title(),
          item.description() == null ? "Examination" : item.description(),
          item.eventDate() != null && item.eventDate().isBefore(LocalDate.now(ZONE)) ? "COMPLETED" : "UPCOMING",
          item.eventDate(),
          null,
          "/school/student/exams"));
    }
    for (EventLite item : events) {
      rows.add(new ActivityItem(
          item.id().toString(),
          "EVENTS",
          item.title(),
          item.eventType(),
          item.eventDate() != null && item.eventDate().isBefore(LocalDate.now(ZONE)) ? "COMPLETED" : "UPCOMING",
          item.eventDate(),
          null,
          "/school/student/events"));
    }
    for (AttendanceDay item : attendance) {
      rows.add(new ActivityItem(
          "att-" + item.day(),
          "ATTENDANCE",
          "Attendance marked " + item.status().charAt(0) + item.status().substring(1).toLowerCase(),
          item.day().toString(),
          "COMPLETED",
          item.day(),
          null,
          "/school/student/attendance"));
    }
    for (FeeRow item : fees) {
      rows.add(new ActivityItem(
          "fee-" + item.month(),
          "FEES",
          item.paid() ? "Fee paid for " + item.month() : "Fee due for " + item.month(),
          "₹" + item.amount(),
          item.paid() ? "COMPLETED" : "PENDING",
          null,
          null,
          "/school/student/fees"));
    }
    for (LeaveRow item : leave) {
      rows.add(new ActivityItem(
          item.id().toString(),
          "ATTENDANCE",
          item.leaveType() + " leave",
          item.fromDate() + " to " + item.toDate(),
          SchoolStudentNoticeService.activityStatusForLeave(item.status()),
          item.fromDate(),
          item.createdAt(),
          "/school/student/attendance"));
    }
    for (NoticeItem item : notices) {
      if ("HOMEWORK".equals(item.category()) || "EXAMINATION".equals(item.category())) {
        continue;
      }
      rows.add(new ActivityItem(
          item.id().toString(),
          item.category(),
          item.title(),
          item.body(),
          item.read() ? "COMPLETED" : "PENDING",
          item.createdAt() == null ? null : LocalDate.ofInstant(item.createdAt(), ZONE),
          item.createdAt(),
          item.link() == null ? "/school/student/notifications" : item.link()));
    }
    String today = dayCode(LocalDate.now(ZONE).getDayOfWeek());
    for (PeriodRow row : timetable) {
      if (!onDay(row.days(), today)) {
        continue;
      }
      rows.add(new ActivityItem(
          row.id() == null ? row.subjectName() + row.startTime() : row.id().toString(),
          "TIMETABLE",
          row.subjectName(),
          row.startTime() + "–" + row.endTime() + (row.room() == null ? "" : " · " + row.room()),
          periodActivityStatus(row),
          LocalDate.now(ZONE),
          null,
          "/school/student/timetable"));
    }
    rows.sort(Comparator.comparing(ActivityItem::day, Comparator.nullsLast(Comparator.reverseOrder()))
        .thenComparing(ActivityItem::at, Comparator.nullsLast(Comparator.reverseOrder())));
    return rows;
  }

  private List<CalendarItem> buildCalendar(
      List<HomeworkLite> homework,
      List<EventLite> exams,
      List<EventLite> events,
      List<FeeRow> fees,
      List<LeaveRow> leave,
      List<PeriodRow> timetable) {
    List<CalendarItem> rows = new ArrayList<>();
    for (HomeworkLite item : homework) {
      if (item.dueAt() == null) {
        continue;
      }
      LocalDate due = LocalDate.ofInstant(item.dueAt(), ZONE);
      rows.add(new CalendarItem(item.id().toString(), item.title(), due, "HOMEWORK", homeworkStatus(item, due), "/school/student/homework"));
    }
    for (EventLite item : exams) {
      rows.add(new CalendarItem(item.id().toString(), item.title(), item.eventDate(), "EXAMINATION", "UPCOMING", "/school/student/exams"));
    }
    for (EventLite item : events) {
      rows.add(new CalendarItem(item.id().toString(), item.title(), item.eventDate(), item.eventType(), "UPCOMING", "/school/student/events"));
    }
    for (FeeRow item : fees) {
      if (item.paid() || item.month() == null || item.month().length() < 7) {
        continue;
      }
      LocalDate due = LocalDate.parse(item.month() + "-10");
      rows.add(new CalendarItem("fee-" + item.month(), "Fee due " + item.month(), due, "FEES", "PENDING", "/school/student/fees"));
    }
    for (LeaveRow item : leave) {
      rows.add(new CalendarItem(item.id().toString(), item.leaveType() + " leave", item.fromDate(), "ATTENDANCE", item.status(), "/school/student/attendance"));
    }
    String today = dayCode(LocalDate.now(ZONE).getDayOfWeek());
    for (PeriodRow row : timetable) {
      if (onDay(row.days(), today)) {
        rows.add(new CalendarItem(
            row.id() == null ? row.subjectName() : row.id().toString(),
            row.subjectName(),
            LocalDate.now(ZONE),
            "TIMETABLE",
            "UPCOMING",
            "/school/student/timetable"));
      }
    }
    return rows;
  }

  private String homeworkStatus(HomeworkLite item, LocalDate due) {
    if ("GRADED".equalsIgnoreCase(item.myStatus())) {
      return "REVIEWED";
    }
    if ("SUBMITTED".equalsIgnoreCase(item.myStatus())) {
      return "SUBMITTED";
    }
    if (due != null && due.isBefore(LocalDate.now(ZONE))) {
      return "OVERDUE";
    }
    return "PENDING";
  }

  private String periodActivityStatus(PeriodRow row) {
    LocalTime now = LocalTime.now(ZONE);
    LocalTime start = parseTime(row.startTime());
    LocalTime end = parseTime(row.endTime());
    if (start == null || end == null) {
      return "UPCOMING";
    }
    if (!now.isBefore(start) && !now.isAfter(end)) {
      return "IN_PROGRESS";
    }
    if (now.isAfter(end)) {
      return "COMPLETED";
    }
    return "UPCOMING";
  }

  private static boolean onDay(String days, String today) {
    if (days == null || days.isBlank()) {
      return !"SAT".equals(today) && !"SUN".equals(today);
    }
    return days.toUpperCase(Locale.ROOT).contains(today);
  }

  private static String dayCode(DayOfWeek day) {
    return switch (day) {
      case MONDAY -> "MON";
      case TUESDAY -> "TUE";
      case WEDNESDAY -> "WED";
      case THURSDAY -> "THU";
      case FRIDAY -> "FRI";
      case SATURDAY -> "SAT";
      case SUNDAY -> "SUN";
    };
  }

  private static LocalTime parseTime(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    try {
      String value = raw.length() == 5 ? raw : raw.substring(0, 5);
      return LocalTime.parse(value);
    } catch (RuntimeException ex) {
      return null;
    }
  }
}
