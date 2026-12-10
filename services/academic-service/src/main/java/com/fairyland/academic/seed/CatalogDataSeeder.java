package com.fairyland.academic.seed;

import com.fairyland.academic.domain.CatalogSubject;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.CourseLesson;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.repo.CatalogSubjectRepository;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CourseLessonRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
@Order(40)
public class CatalogDataSeeder implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(CatalogDataSeeder.class);
  private static final UUID HISTORY = UUID.fromString("d1000000-0000-4000-8000-000000000001");
  private static final UUID GEOGRAPHY = UUID.fromString("d1000000-0000-4000-8000-000000000002");
  private static final UUID SCIENCE = UUID.fromString("d1000000-0000-4000-8000-000000000003");
  private static final UUID MATHS = UUID.fromString("d1000000-0000-4000-8000-000000000004");
  private static final UUID RAJASTHAN = UUID.fromString("d1000000-0000-4000-8000-000000000010");
  private static final UUID CHAMPAJI = UUID.fromString("d1000000-0000-4000-8000-000000000020");
  private static final UUID BEGUSARAI = UUID.fromString("d1000000-0000-4000-8000-000000000030");

  private final CatalogSubjectRepository subjects;
  private final CourseRepository courses;
  private final CourseChapterRepository chapters;
  private final CourseLessonRepository lessons;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final NamedParameterJdbcTemplate jdbc;

  @Value("${coaching.student.id:c1000000-0000-4000-8000-000000000201}")
  private String coachingStudentId;

  public CatalogDataSeeder(
      CatalogSubjectRepository subjects,
      CourseRepository courses,
      CourseChapterRepository chapters,
      CourseLessonRepository lessons,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      NamedParameterJdbcTemplate jdbc) {
    this.subjects = subjects;
    this.courses = courses;
    this.chapters = chapters;
    this.lessons = lessons;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.jdbc = jdbc;
  }

  @Override
  @Transactional
  public void run(ApplicationArguments args) {
    UUID admin = firstUser("SUPER_ADMIN");
    UUID teacher = firstUser("TEACHER");
    if (admin == null) {
      log.warn("Skip catalog seed: no admin user");
      return;
    }
    subject(HISTORY, "History", "Main subject available in the coaching app", "HISTORY", 0, admin);
    subject(GEOGRAPHY, "Geography", "Physical and human geography courses", "GEOGRAPHY", 1, admin);
    subject(SCIENCE, "Science", "Physics, chemistry and biology courses", "SCIENCE", 2, admin);
    subject(MATHS, "Maths", "Class-wise mathematics courses", "MATHS", 3, admin);

    course(
        RAJASTHAN,
        HISTORY,
        "Rajasthan History",
        "Complete Rajasthan History with 15 video lessons across Ancient, Medieval and Modern Rajasthan.",
        new BigDecimal("499"),
        400,
        "https://images.unsplash.com/photo-1477587458883-47145ed94245?auto=format&fit=crop&w=1200&q=80",
        "History Faculty",
        admin,
        teacher);
    course(
        CHAMPAJI,
        HISTORY,
        "Champaji Movement",
        "Introduction, major events and important leaders of the Champaji Movement.",
        new BigDecimal("299"),
        400,
        "https://images.unsplash.com/photo-1524492412676-0e3d3aa5d0f3?auto=format&fit=crop&w=1200&q=80",
        "History Faculty",
        admin,
        teacher);
    course(
        BEGUSARAI,
        HISTORY,
        "Begusarai Movement",
        "Background, movement history and results with 20 video lessons.",
        new BigDecimal("399"),
        400,
        "https://images.unsplash.com/photo-1524499982521-1ffd58dd89ea?auto=format&fit=crop&w=1200&q=80",
        "History Faculty",
        admin,
        teacher);

    UUID ancient = chapter(RAJASTHAN, "Ancient Rajasthan", "Chapter 1 – Ancient Rajasthan", 0);
    UUID medieval = chapter(RAJASTHAN, "Medieval Rajasthan", "Chapter 2 – Medieval Rajasthan", 1);
    UUID modern = chapter(RAJASTHAN, "Modern Rajasthan", "Chapter 3 – Modern Rajasthan", 2);
    lesson(RAJASTHAN, ancient, "Introduction to Rajasthan History", 0, true, 1530);
    lesson(RAJASTHAN, ancient, "Ancient Civilizations", 1, false, 1935);
    lesson(RAJASTHAN, ancient, "Major Historical Sites", 2, false, 1720);
    lesson(RAJASTHAN, ancient, "Important Dynasties", 3, false, 2120);
    lesson(RAJASTHAN, medieval, "Rajput Kingdoms", 4, false, 1680);
    lesson(RAJASTHAN, medieval, "Forts and Palaces", 5, false, 1540);
    lesson(RAJASTHAN, modern, "Colonial Period", 6, false, 1620);
    lesson(RAJASTHAN, modern, "Integration of Princely States", 7, false, 1480);

    UUID intro = chapter(CHAMPAJI, "Introduction", "Start here", 0);
    chapter(CHAMPAJI, "Major Events", "Timeline of the movement", 1);
    chapter(CHAMPAJI, "Important Leaders", "People who shaped the movement", 2);
    lesson(CHAMPAJI, intro, "What was the Champaji Movement?", 0, true, 840);

    UUID background = chapter(BEGUSARAI, "Background", "Context of the movement", 0);
    chapter(BEGUSARAI, "Movement History", "How it unfolded", 1);
    chapter(BEGUSARAI, "Results", "Outcomes and legacy", 2);
    lesson(BEGUSARAI, background, "Begusarai Movement overview", 0, true, 960);

    enrollStudent(RAJASTHAN);
    log.info("Seeded catalog subjects and History courses");
  }

  private void subject(UUID id, String title, String description, String code, int order, UUID admin) {
    if (subjects.existsById(id) || subjects.existsByTitleIgnoreCase(title)) {
      return;
    }
    CatalogSubject row = new CatalogSubject();
    row.setId(id);
    row.setTitle(title);
    row.setDescription(description);
    row.setCode(code);
    row.setSortOrder(order);
    row.setPublished(true);
    row.setCreatedBy(admin);
    subjects.save(row);
  }

  private void course(
      UUID id,
      UUID subjectId,
      String title,
      String description,
      BigDecimal price,
      int days,
      String banner,
      String teacherName,
      UUID admin,
      UUID teacher) {
    if (courses.existsById(id)) {
      assignTeacher(id, teacher);
      return;
    }
    Course course = new Course();
    course.setId(id);
    course.setTitle(title);
    course.setDescription(description);
    course.setPriceInr(price);
    course.setListPriceInr(price);
    course.setFree(false);
    course.setDiscountEnabled(false);
    course.setLifetime(false);
    course.setValidityDays(days);
    course.setStartAt(Instant.now().minus(1, ChronoUnit.DAYS));
    course.setEndAt(Instant.now().plus(5 * 365, ChronoUnit.DAYS));
    course.setPublished(true);
    course.setCatalogSubjectId(subjectId);
    course.setApprovalStatus("APPROVED");
    course.setBannerUrl(banner);
    course.setTeacherDisplayName(teacherName);
    course.setLanguage("English");
    course.setLectureCount(title.startsWith("Rajasthan") ? 15 : title.startsWith("Champaji") ? 10 : 20);
    course.setDurationLabel("400 days");
    course.setCreatedBy(admin);
    courses.save(course);
    assignTeacher(id, teacher);
  }

  private void assignTeacher(UUID courseId, UUID teacher) {
    if (teacher == null || teachers.existsByCourseIdAndTeacherId(courseId, teacher)) {
      return;
    }
    CourseTeacher assignment = new CourseTeacher();
    assignment.setCourseId(courseId);
    assignment.setTeacherId(teacher);
    teachers.save(assignment);
  }

  private UUID chapter(UUID courseId, String title, String description, int order) {
    return chapters.findByCourseIdOrderBySortOrderAsc(courseId).stream()
        .filter(row -> title.equalsIgnoreCase(row.getTitle()))
        .map(CourseChapter::getId)
        .findFirst()
        .orElseGet(() -> {
          CourseChapter chapter = new CourseChapter();
          chapter.setCourseId(courseId);
          chapter.setTitle(title);
          chapter.setDescription(description);
          chapter.setSortOrder(order);
          return chapters.save(chapter).getId();
        });
  }

  private void lesson(UUID courseId, UUID chapterId, String title, int sequence, boolean preview, int seconds) {
    boolean exists = lessons.findByCourseIdOrderBySequenceNoAsc(courseId).stream().anyMatch(row -> title.equalsIgnoreCase(row.getTitle()));
    if (exists) {
      return;
    }
    CourseLesson lesson = new CourseLesson();
    lesson.setCourseId(courseId);
    lesson.setChapterId(chapterId);
    lesson.setTitle(title);
    lesson.setDescription(title);
    lesson.setSourceType("YOUTUBE");
    lesson.setExternalUrl("https://www.youtube.com/watch?v=jNQXAC9IVRw");
    lesson.setDurationSeconds(seconds);
    lesson.setSequenceNo(sequence);
    lesson.setPreview(preview);
    lesson.setStatus("PUBLISHED");
    lesson.setPublishAt(Instant.now());
    lesson.setCreatedBy(courses.findById(courseId).map(Course::getCreatedBy).orElse(courseId));
    lessons.save(lesson);
  }

  private void enrollStudent(UUID courseId) {
    UUID studentId = UUID.fromString(coachingStudentId);
    if (enrollments.existsByCourseIdAndStudentId(courseId, studentId)) {
      return;
    }
    Enrollment enrollment = new Enrollment();
    enrollment.setCourseId(courseId);
    enrollment.setStudentId(studentId);
    enrollment.setPaymentId(UUID.randomUUID());
    enrollment.setStatus("ACTIVE");
    enrollment.setActivatedAt(Instant.now());
    enrollment.setExpiresAt(Instant.now().plus(400, ChronoUnit.DAYS));
    enrollments.save(enrollment);
  }

  private UUID firstUser(String role) {
    try {
      List<UUID> ids = jdbc.query(
          "SELECT id FROM users WHERE role = :role AND active = true ORDER BY created_at LIMIT 1",
          Map.of("role", role),
          (rs, row) -> rs.getObject("id", UUID.class));
      return ids.isEmpty() ? null : ids.get(0);
    } catch (RuntimeException ex) {
      return null;
    }
  }
}
