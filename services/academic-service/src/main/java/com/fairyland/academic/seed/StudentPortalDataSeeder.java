package com.fairyland.academic.seed;

import com.fairyland.academic.config.ModuleQueryProperties;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Component;

@Component
@Order(30)
public class StudentPortalDataSeeder implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(StudentPortalDataSeeder.class);
  private final NamedParameterJdbcTemplate jdbc;
  private final ModuleQueryProperties queries;

  @Value("${school.student.id:c1000000-0000-4000-8000-000000000101}")
  private String schoolStudentId;
  @Value("${school.section.id:a0000000-0000-4000-8000-000000000002}")
  private String schoolSectionId;
  @Value("${school.fee.month:2026-12}")
  private String feeMonth;
  @Value("${school.fee.amount:4500}")
  private String feeAmount;
  @Value("${coaching.student.id:c1000000-0000-4000-8000-000000000201}")
  private String coachingStudentId;

  public StudentPortalDataSeeder(NamedParameterJdbcTemplate jdbc, ModuleQueryProperties queries) {
    this.jdbc = jdbc;
    this.queries = queries;
  }

  @Override
  public void run(ApplicationArguments args) {
    seedSchool();
    seedCoaching();
  }

  private void seedSchool() {
    UUID studentId = UUID.fromString(schoolStudentId);
    UUID sectionId = UUID.fromString(schoolSectionId);
    runQuiet("enroll-section", queries.school("enroll-section"), Map.of(
        "studentId", studentId,
        "sectionId", sectionId));
    runQuiet("insert-fee", queries.school("insert-fee"), Map.of(
        "studentId", studentId,
        "month", feeMonth,
        "amount", feeAmount));
    runQuiet("insert-fee-due", queries.school("insert-fee-due"), Map.of(
        "studentId", studentId,
        "month", "2027-01",
        "amount", "4500"));
    LocalDate today = LocalDate.now();
    for (int i = 0; i < 5; i++) {
      LocalDate day = today.minusDays(i);
      if (day.getDayOfWeek().getValue() > 5) {
        continue;
      }
      runQuiet("insert-attendance", queries.school("insert-attendance"), Map.of(
          "studentId", studentId,
          "day", day,
          "present", i != 2));
    }
    seedNotice(studentId, "HOMEWORK", "New homework assigned by Mathematics teacher",
        "Complete the algebra worksheet. Submit by tomorrow.", "/school/student/homework", "seed-hw-1");
    seedNotice(studentId, "EXAMINATION", "Tomorrow's Science examination reminder",
        "Science paper starts at 10:00 AM. Bring your admit card.", "/school/student/exams", "seed-exam-1");
    seedNotice(studentId, "ATTENDANCE", "Your attendance was marked Present",
        "Today's attendance has been recorded as Present.", "/school/student/attendance", "seed-att-1");
    seedNotice(studentId, "FEES", "Fee payment is due",
        "January 2027 school fees of ₹4500 are pending.", "/school/student/fees", "seed-fee-1");
    seedNotice(studentId, "EVENTS", "School annual function registration is open",
        "Register to take part in the annual day cultural programme.", "/school/student/events", "seed-event-1");
    seedNotice(studentId, "ANNOUNCEMENTS", "Timetable updated",
        "Your Science period time has changed this week.", "/school/student/timetable", "seed-tt-1");
    seedNotice(studentId, "ACADEMIC", "Achievement unlocked",
        "You were recognised for inter-school quiz participation.", "/school/student/achievements", "seed-ach-1");
    runQuiet("insert-leave", queries.school("insert-leave"), Map.of(
        "studentId", studentId,
        "leaveType", "SICK",
        "fromDate", today.minusDays(10),
        "toDate", today.minusDays(9),
        "reason", "Fever",
        "status", "APPROVED"));
    runQuiet("insert-event", queries.school("insert-event"), Map.of(
        "title", "Science term examination",
        "day", today.plusDays(6),
        "eventType", "EXAM",
        "description", "Class-wise science paper in the exam hall."));
    runQuiet("insert-event", queries.school("insert-event"), Map.of(
        "title", "Annual day function",
        "day", today.plusDays(18),
        "eventType", "EVENT",
        "description", "School annual cultural programme. Registration is open."));
    runQuiet("insert-event", queries.school("insert-event"), Map.of(
        "title", "Winter holiday",
        "day", today.plusDays(12),
        "eventType", "HOLIDAY",
        "description", "School closed for winter break."));
    log.info("Seeded school student data for {}", studentId);
  }

  private void seedNotice(UUID studentId, String category, String title, String body, String link, String referenceId) {
    runQuiet("insert-notice", queries.school("insert-notice"), Map.of(
        "studentId", studentId,
        "category", category,
        "title", title,
        "body", body,
        "link", link,
        "referenceId", referenceId));
  }

  private void seedCoaching() {
    runQuiet("insert-demo-course", queries.coaching("insert-demo-course"), Map.of(
        "id", UUID.fromString("a1000000-0000-4000-8000-000000000010"),
        "title", "Complete Mathematics – Class 10",
        "description", "Complete mathematics preparation with recorded lectures, live sessions, practice tests and downloadable notes.",
        "price", "4000",
        "listPrice", "5000",
        "bannerUrl", "https://images.unsplash.com/photo-1635070041078-e363dbe005cb?auto=format&fit=crop&w=1600&q=80",
        "objectives", "Master algebra, geometry and trigonometry for Class 10\nSolve board-style questions with step-by-step methods\nAttend 3 live doubt classes every week\nDownload notes, assignments and practice tests"));
    runQuiet("enroll-course", queries.coaching("enroll-course"), Map.of(
        "studentId", UUID.fromString(coachingStudentId)));
    log.info("Seeded coaching student data for {}", coachingStudentId);
  }

  private void runQuiet(String name, String sql, Map<String, Object> params) {
    if (sql == null || sql.isBlank()) {
      log.warn("Missing SQL {}", name);
      return;
    }
    try {
      jdbc.update(sql, new MapSqlParameterSource(params));
    } catch (RuntimeException ex) {
      log.warn("Could not run {}: {}", name, ex.getMessage());
    }
  }
}
