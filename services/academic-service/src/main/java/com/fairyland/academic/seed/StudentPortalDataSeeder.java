package com.fairyland.academic.seed;

import com.fairyland.academic.config.ModuleQueryProperties;
import java.time.LocalDate;
import java.util.List;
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
    UUID courseId = UUID.fromString("a1000000-0000-4000-8000-000000000010");
    UUID subjectId = UUID.fromString("a1000000-0000-4000-8000-000000000011");
    runQuiet("insert-demo-subject", queries.coaching("insert-demo-subject"), Map.of(
        "id", subjectId,
        "courseId", courseId,
        "title", "Algebra",
        "description", "Chapter-wise algebra lectures, quizzes and practice tests for Class 10."));
    Map<String, Object> enrollParams = Map.of(
        "courseId", courseId,
        "studentId", UUID.fromString(coachingStudentId));
    runQuiet("enroll-demo-course", queries.coaching("enroll-demo-course"), enrollParams);
    runQuiet("enroll-demo-course-basic", queries.coaching("enroll-demo-course-basic"), enrollParams);
    runQuiet("assign-demo-teacher", queries.coaching("assign-demo-teacher"), Map.of(
        "courseId", courseId,
        "subjectId", subjectId));
    seedDemoAssessments(courseId, subjectId);
    log.info("Seeded coaching student data for {}", coachingStudentId);
  }

  private void seedDemoAssessments(UUID courseId, UUID subjectId) {
    UUID quizId = UUID.fromString("b1000000-0000-4000-8000-000000000010");
    runQuiet("insert-demo-quiz", queries.coaching("insert-demo-quiz"), Map.of(
        "id", quizId,
        "courseId", courseId,
        "subjectId", subjectId,
        "title", "Algebra basics"));
    seedQuizQuestion(quizId, "b1000000-0000-4000-8000-000000000011", 0,
        "What is the value of x if 2x + 4 = 10?",
        List.of("2", "3", "6", "8"), 1);
    seedQuizQuestion(quizId, "b1000000-0000-4000-8000-000000000012", 1,
        "Which of these is a linear equation?",
        List.of("x^2 + 1 = 0", "2x + 3 = 7", "x^3 = 8", "1/x = 4"), 1);
    seedQuizQuestion(quizId, "b1000000-0000-4000-8000-000000000013", 2,
        "The square of 12 is:",
        List.of("24", "112", "144", "164"), 2);

    UUID testId = UUID.fromString("b1000000-0000-4000-8000-000000000040");
    runQuiet("insert-demo-test", queries.coaching("insert-demo-test"), Map.of(
        "id", testId,
        "courseId", courseId,
        "subjectId", subjectId,
        "name", "Chapter 4 practice test",
        "description", "Short MCQ test on algebra. Instant score after submit."));
    seedTestQuestion(testId, "b1000000-0000-4000-8000-000000000041", 0,
        "Solve: 5x = 20. What is x?",
        List.of("2", "4", "5", "15"), 1);
    seedTestQuestion(testId, "b1000000-0000-4000-8000-000000000042", 1,
        "The coefficient of x in 7x - 3 is:",
        List.of("3", "-3", "7", "x"), 2);
    seedTestQuestion(testId, "b1000000-0000-4000-8000-000000000043", 2,
        "True or false: every linear equation has exactly one solution.",
        List.of("True", "False", "Only when x is positive", "Cannot say"), 0);
  }

  private void seedQuizQuestion(UUID quizId, String questionId, int order, String prompt, List<String> options, int correct) {
    UUID qid = UUID.fromString(questionId);
    runQuiet("insert-demo-question", queries.coaching("insert-demo-question"), Map.of(
        "id", qid,
        "quizId", quizId,
        "prompt", prompt,
        "sortOrder", order));
    for (int i = 0; i < options.size(); i++) {
      runQuiet("insert-demo-option", queries.coaching("insert-demo-option"), Map.of(
          "id", UUID.fromString("b1000000-0000-4000-8000-" + String.format("%012d", 21 + order * 4 + i)),
          "questionId", qid,
          "text", options.get(i),
          "correct", i == correct,
          "sortOrder", i));
    }
  }

  private void seedTestQuestion(UUID testId, String questionId, int order, String text, List<String> options, int correct) {
    UUID qid = UUID.fromString(questionId);
    runQuiet("insert-demo-test-question", queries.coaching("insert-demo-test-question"), Map.of(
        "id", qid,
        "testId", testId,
        "text", text,
        "sortOrder", order));
    for (int i = 0; i < options.size(); i++) {
      runQuiet("insert-demo-test-option", queries.coaching("insert-demo-test-option"), Map.of(
          "id", UUID.fromString("b1000000-0000-4000-8000-" + String.format("%012d", 51 + order * 4 + i)),
          "questionId", qid,
          "value", options.get(i),
          "correct", i == correct,
          "sortOrder", i));
    }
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
