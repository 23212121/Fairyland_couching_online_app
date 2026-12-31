package com.fairyland.academic.service;

import com.fairyland.academic.domain.CatalogSubject;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.CourseLesson;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.domain.LessonProgress;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.CatalogDtos.BulkLessonsRequest;
import com.fairyland.academic.dto.CatalogDtos.CatalogCourseCard;
import com.fairyland.academic.dto.CatalogDtos.CatalogCourseDetail;
import com.fairyland.academic.dto.CatalogDtos.CatalogStats;
import com.fairyland.academic.dto.CatalogDtos.ChapterView;
import com.fairyland.academic.dto.CatalogDtos.CourseSubjectView;
import com.fairyland.academic.dto.CatalogDtos.SubjectManagementView;
import com.fairyland.academic.dto.CatalogDtos.CreateCatalogCourseRequest;
import com.fairyland.academic.dto.CatalogDtos.CreateLessonRequest;
import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.CatalogDtos.PlayView;
import com.fairyland.academic.dto.CatalogDtos.PortalLessonRow;
import com.fairyland.academic.dto.CatalogDtos.ProgressRequest;
import com.fairyland.academic.dto.CatalogDtos.PurchaseRow;
import com.fairyland.academic.dto.CatalogDtos.SubjectView;
import com.fairyland.academic.dto.CatalogDtos.UpsertChapterRequest;
import com.fairyland.academic.dto.CatalogDtos.UpsertCourseSubjectRequest;
import com.fairyland.academic.dto.CatalogDtos.UpsertSubjectRequest;
import com.fairyland.academic.repo.CatalogSubjectRepository;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CourseLessonRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.LessonProgressRepository;
import com.fairyland.academic.repo.SubjectRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StoredObject;
import java.io.InputStream;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CatalogService {
  private static final Set<String> THUMBNAIL_EXTENSIONS = Set.of("jpg", "jpeg", "png", "gif", "webp");

  private final CatalogSubjectRepository subjects;
  private final CourseRepository courses;
  private final CourseChapterRepository chapters;
  private final CourseLessonRepository lessons;
  private final LessonProgressRepository progress;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final SubjectRepository courseSubjects;
  private final AccessService access;
  private final ObjectStorage storage;
  private final IdentityClient identity;

  public CatalogService(
      CatalogSubjectRepository subjects,
      CourseRepository courses,
      CourseChapterRepository chapters,
      CourseLessonRepository lessons,
      LessonProgressRepository progress,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      SubjectRepository courseSubjects,
      AccessService access,
      ObjectStorage storage,
      IdentityClient identity) {
    this.subjects = subjects;
    this.courses = courses;
    this.chapters = chapters;
    this.lessons = lessons;
    this.progress = progress;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.courseSubjects = courseSubjects;
    this.access = access;
    this.storage = storage;
    this.identity = identity;
  }

  public CatalogStats stats(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<Course> visible = staffCourses(user);
    long videoCount = visible.stream().mapToLong(course -> lessons.countByCourseId(course.getId())).sum();
    long enrolled = visible.stream().mapToLong(course -> enrollments.countByCourseId(course.getId())).sum();
    long pending = visible.stream().filter(course -> "PENDING".equalsIgnoreCase(course.getApprovalStatus())).count();
    return new CatalogStats(subjects.count(), visible.size(), videoCount, enrolled, pending);
  }

  public List<SubjectView> listSubjects(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    return subjects.findAllByOrderBySortOrderAscTitleAsc().stream()
        .filter(row -> user.role().isAdmin() || user.role() == Role.TEACHER || row.isPublished())
        .map(this::subjectView)
        .toList();
  }

  @Transactional
  public SubjectView createSubject(AuthenticatedUser user, UpsertSubjectRequest request) {
    AccessGuard.requireAdmin(user);
    if (subjects.existsByTitleIgnoreCase(request.title().trim())) {
      throw new ApiException(HttpStatus.CONFLICT, "That subject already exists");
    }
    CatalogSubject row = new CatalogSubject();
    row.setTitle(request.title().trim());
    row.setDescription(blankToNull(request.description()));
    row.setCode(blankToNull(request.code()));
    row.setPublished(request.published() == null || request.published());
    row.setSortOrder((int) subjects.count());
    row.setCreatedBy(user.id());
    return subjectView(subjects.save(row));
  }

  @Transactional
  public SubjectView updateSubject(AuthenticatedUser user, UUID id, UpsertSubjectRequest request) {
    AccessGuard.requireAdmin(user);
    CatalogSubject row = subjects.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    row.setTitle(request.title().trim());
    row.setDescription(blankToNull(request.description()));
    row.setCode(blankToNull(request.code()));
    if (request.published() != null) {
      row.setPublished(request.published());
    }
    return subjectView(subjects.save(row));
  }

  public List<CatalogCourseCard> explore(AuthenticatedUser user, UUID subjectId, String query) {
    AccessGuard.requireCoachingAccess(user);
    String needle = query == null ? "" : query.trim().toLowerCase(Locale.ROOT);
    return staffOrPublished(user).stream()
        .filter(course -> course.getCatalogSubjectId() != null)
        .filter(course -> subjectId == null || subjectId.equals(course.getCatalogSubjectId()))
        .filter(course -> matchesExplore(course, needle))
        .map(course -> card(user, course))
        .toList();
  }

  public List<PortalLessonRow> portalLessons(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    List<Course> visible;
    if (user.role() == Role.STUDENT) {
      visible = courses.findByPublishedTrueOrderByStartAtAsc().stream()
          .filter(course -> course.getApprovalStatus() == null || "APPROVED".equalsIgnoreCase(course.getApprovalStatus()))
          .toList();
    } else {
      visible = staffCourses(user);
    }
    List<PortalLessonRow> rows = new ArrayList<>();
    for (Course course : visible) {
      boolean entitled = entitled(user, course);
      if (user.role() == Role.STUDENT && !entitled && !hasPreviewLesson(course.getId())) {
        continue;
      }
      String subjectTitle = course.getCatalogSubjectId() == null
          ? course.getTitle()
          : subjects.findById(course.getCatalogSubjectId()).map(CatalogSubject::getTitle).orElse(course.getTitle());
      Map<UUID, String> chapterTitles = chapters.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
          .collect(Collectors.toMap(CourseChapter::getId, CourseChapter::getTitle, (a, b) -> a));
      for (CourseLesson lesson : lessons.findByCourseIdOrderBySequenceNoAsc(course.getId())) {
        if (!visibleLesson(user, lesson, entitled)) {
          continue;
        }
        String chapterTitle = lesson.getChapterId() == null
            ? "Course videos"
            : chapterTitles.getOrDefault(lesson.getChapterId(), "Course videos");
        rows.add(new PortalLessonRow(
            lesson.getId(),
            lesson.getTitle(),
            course.getTitle(),
            chapterTitle,
            subjectTitle,
            course.getClassName(),
            course.getSectionName(),
            lessonFileName(lesson),
            "UPLOAD".equalsIgnoreCase(lesson.getSourceType()) ? "video/mp4" : "text/uri-list",
            lesson.getCreatedAt(),
            lesson.getStatus() == null ? "published" : lesson.getStatus().toLowerCase(Locale.ROOT),
            lesson.isPreview(),
            entitled));
      }
    }
    return rows;
  }

  public List<CatalogCourseCard> myLearning(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    if (user.role() != Role.STUDENT) {
      return staffCourses(user).stream().map(course -> card(user, course)).toList();
    }
    return courses.findByPublishedTrueOrderByStartAtAsc().stream()
        .filter(course -> course.getApprovalStatus() == null || "APPROVED".equalsIgnoreCase(course.getApprovalStatus()))
        .filter(course -> {
          AccessState state = access.stateFor(user, course);
          return state == AccessState.ACTIVE || state == AccessState.NOT_STARTED;
        })
        .sorted(Comparator.comparing(Course::getCreatedAt).reversed())
        .map(course -> card(user, course))
        .toList();
  }

  private boolean matchesExplore(Course course, String needle) {
    if (needle.isEmpty()) {
      return true;
    }
    CatalogSubject subject = course.getCatalogSubjectId() == null
        ? null
        : subjects.findById(course.getCatalogSubjectId()).orElse(null);
    return contains(course.getTitle(), needle)
        || contains(course.getDescription(), needle)
        || contains(course.getTeacherDisplayName(), needle)
        || contains(course.getLanguage(), needle)
        || (subject != null && (contains(subject.getTitle(), needle) || contains(subject.getCode(), needle)));
  }

  private static boolean contains(String value, String needle) {
    return value != null && value.toLowerCase(Locale.ROOT).contains(needle);
  }

  @Transactional
  public CatalogCourseCard createCourse(AuthenticatedUser user, CreateCatalogCourseRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    CatalogSubject subject = subjects.findById(request.catalogSubjectId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    boolean admin = user.role().isAdmin();
    boolean publish = admin && Boolean.TRUE.equals(request.publish());
    Course course = new Course();
    course.setTitle(request.title().trim());
    course.setDescription(blankToNull(request.description()));
    boolean free = Boolean.TRUE.equals(request.free());
    BigDecimal price = request.priceInr() == null ? BigDecimal.ZERO : request.priceInr();
    course.setFree(free);
    course.setPriceInr(free ? BigDecimal.ZERO : price);
    course.setListPriceInr(price);
    course.setDiscountEnabled(false);
    course.setLifetime(false);
    int days = request.validityDays() == null || request.validityDays() < 1 ? 400 : request.validityDays();
    course.setValidityDays(days);
    course.setStartAt(Instant.now());
    course.setEndAt(Instant.now().plus(5 * 365, ChronoUnit.DAYS));
    course.setPublished(publish);
    course.setCatalogSubjectId(subject.getId());
    course.setApprovalStatus(admin ? "APPROVED" : "PENDING");
    course.setBannerUrl(blankToNull(request.bannerUrl()));
    List<String> teacherNames = new ArrayList<>();
    List<UUID> teacherIds = request.teacherIds() == null ? List.of() : request.teacherIds();
    for (UUID teacherId : teacherIds) {
      if (teacherId == null) continue;
      UserInfo teacher = identity.user(teacherId);
      if (teacher.role() != Role.TEACHER) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a teacher account");
      }
      if (teacher.fullName() != null && !teacher.fullName().isBlank()) {
        teacherNames.add(teacher.fullName().trim());
      }
    }
    course.setTeacherDisplayName(!teacherNames.isEmpty()
        ? String.join(", ", teacherNames)
        : (blankToNull(request.teacherDisplayName()) != null
            ? request.teacherDisplayName().trim()
            : (user.fullName() == null ? "Faculty" : user.fullName())));
    course.setCreatedBy(user.id());
    course.setLanguage("English");
    courses.save(course);
    ensureDefaultSubject(course, subject.getTitle(), subject.getDescription());
    if (user.role() == Role.TEACHER && !teachers.existsByCourseIdAndTeacherId(course.getId(), user.id())) {
      CourseTeacher assignment = new CourseTeacher();
      assignment.setCourseId(course.getId());
      assignment.setTeacherId(user.id());
      teachers.save(assignment);
    }
    for (UUID teacherId : teacherIds) {
      if (teacherId == null || teachers.existsByCourseIdAndTeacherIdAndSubjectIdIsNull(course.getId(), teacherId)) {
        continue;
      }
      CourseTeacher assignment = new CourseTeacher();
      assignment.setCourseId(course.getId());
      assignment.setTeacherId(teacherId);
      teachers.save(assignment);
    }
    return card(user, course);
  }

  @Transactional
  public CatalogCourseCard approve(AuthenticatedUser user, UUID courseId, boolean approve) {
    AccessGuard.requireAdmin(user);
    Course course = access.requireCourse(courseId);
    course.setApprovalStatus(approve ? "APPROVED" : "REJECTED");
    course.setPublished(approve);
    return card(user, courses.save(course));
  }

  public CatalogCourseDetail courseDetail(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireCoachingAccess(user);
    Course course = access.requireCourse(courseId);
    if (user.role() == Role.STUDENT && !course.isPublished() && access.stateFor(user, course) != AccessState.ACTIVE) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Course not found");
    }
    boolean entitled = entitled(user, course);
    Map<UUID, LessonProgress> mine = user.role() == Role.STUDENT
        ? progress.findByCourseIdAndStudentId(courseId, user.id()).stream()
            .collect(Collectors.toMap(LessonProgress::getLessonId, row -> row, (a, b) -> a))
        : Map.of();
    List<CourseLesson> lessonRows = lessons.findByCourseIdOrderBySequenceNoAsc(courseId);
    List<CourseChapter> chapterRows = chapters.findByCourseIdOrderBySortOrderAsc(courseId);
    Map<UUID, List<CourseLesson>> byChapter = new LinkedHashMap<>();
    List<CourseLesson> loose = new ArrayList<>();
    for (CourseLesson lesson : lessonRows) {
      if (!visibleLesson(user, lesson, entitled)) {
        continue;
      }
      if (lesson.getChapterId() == null) {
        loose.add(lesson);
      } else {
        byChapter.computeIfAbsent(lesson.getChapterId(), ignored -> new ArrayList<>()).add(lesson);
      }
    }
    List<ChapterView> chapterViews = new ArrayList<>();
    for (CourseChapter chapter : chapterRows) {
      if (user.role() == Role.STUDENT && !chapter.isActive()) {
        continue;
      }
      List<LessonView> items = byChapter.getOrDefault(chapter.getId(), List.of()).stream()
          .map(lesson -> lessonView(lesson, entitled, mine.get(lesson.getId())))
          .toList();
      chapterViews.add(chapterView(chapter, items));
    }
    List<CourseSubjectView> subjectViews = courseSubjectViews(user, courseId, chapterViews);
    UUID continueId = null;
    String continueTitle = null;
    for (CourseLesson lesson : lessonRows) {
      if (!entitled && !lesson.isPreview()) {
        continue;
      }
      LessonProgress row = mine.get(lesson.getId());
      if (row == null || !row.isCompleted()) {
        continueId = lesson.getId();
        continueTitle = lesson.getTitle();
        break;
      }
    }
    int completed = completedPublishedCount(user, course, lessonRows);
    return new CatalogCourseDetail(
        card(user, course),
        chapterViews,
        loose.stream().map(lesson -> lessonView(lesson, entitled, mine.get(lesson.getId()))).toList(),
        course.getObjectives(),
        entitled,
        completed,
        continueId,
        continueTitle,
        subjectViews);
  }

  public List<CourseSubjectView> listCourseSubjects(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireCoachingAccess(user);
    access.requireCourse(courseId);
    if (user.role() == Role.TEACHER) {
      access.requireManager(user, courseId);
    }
    return courseSubjectViews(user, courseId, List.of());
  }

  public List<SubjectManagementView> listManagedSubjects(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<Course> visible;
    if (user.role().isAdmin()) {
      visible = courses.findAllByOrderByCreatedAtDesc();
    } else {
      List<UUID> ids = teachers.findByTeacherId(user.id()).stream().map(CourseTeacher::getCourseId).distinct().toList();
      visible = ids.isEmpty() ? List.of() : courses.findByIdIn(ids);
    }
    List<SubjectManagementView> rows = new ArrayList<>();
    for (Course course : visible) {
      for (Subject subject : courseSubjects.findByCourseIdOrderBySortOrderAsc(course.getId())) {
        if (user.role() == Role.TEACHER && !teacherCanViewSubject(user.id(), subject)) {
          continue;
        }
        rows.add(subjectManagementView(course, subject));
      }
    }
    return rows;
  }

  public SubjectManagementView getManagedSubject(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireTeacherOrAdmin(user);
    Subject subject = courseSubjects.findById(subjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    Course course = access.requireCourse(subject.getCourseId());
    if (user.role() == Role.TEACHER) {
      access.requireManager(user, course.getId());
      if (!teacherCanViewSubject(user.id(), subject)) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this subject");
      }
    }
    return subjectManagementView(course, subject);
  }

  @Transactional
  public CourseSubjectView addCourseSubject(AuthenticatedUser user, UUID courseId, UpsertCourseSubjectRequest request) {
    AccessGuard.requireAdmin(user);
    access.requireCourse(courseId);
    String title = request.title().trim();
    requireUniqueSubjectTitle(courseId, title, null);
    Subject row = new Subject();
    row.setCourseId(courseId);
    row.setTitle(title);
    row.setCode(blankToNull(request.code()));
    row.setDescription(blankToNull(request.description()));
    row.setImageUrl(blankToNull(request.imageUrl()));
    row.setSortOrder(request.sortOrder() == null ? courseSubjects.findByCourseIdOrderBySortOrderAsc(courseId).size() : request.sortOrder());
    row.setActive(request.active() == null || request.active());
    courseSubjects.save(row);
    return courseSubjectView(row, List.of());
  }

  @Transactional
  public CourseSubjectView updateCourseSubject(AuthenticatedUser user, UUID subjectId, UpsertCourseSubjectRequest request) {
    AccessGuard.requireAdmin(user);
    Subject row = courseSubjects.findById(subjectId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    String title = request.title().trim();
    requireUniqueSubjectTitle(row.getCourseId(), title, row.getId());
    row.setTitle(title);
    row.setDescription(blankToNull(request.description()));
    if (request.code() != null) {
      row.setCode(blankToNull(request.code()));
    }
    if (request.imageUrl() != null) {
      row.setImageUrl(blankToNull(request.imageUrl()));
    }
    if (request.sortOrder() != null) {
      row.setSortOrder(request.sortOrder());
    }
    if (request.active() != null) {
      row.setActive(request.active());
    }
    courseSubjects.save(row);
    return courseSubjectView(row, List.of());
  }

  @Transactional
  public SubjectManagementView attachSubjectImage(AuthenticatedUser user, UUID subjectId, MultipartFile image) {
    AccessGuard.requireAdmin(user);
    Subject row = courseSubjects.findById(subjectId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    if (image == null || image.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a subject image");
    }
    row.setImageUrl(storeLessonThumbnail(row.getCourseId(), image));
    courseSubjects.save(row);
    return subjectManagementView(access.requireCourse(row.getCourseId()), row);
  }

  @Transactional
  public void deleteCourseSubject(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireAdmin(user);
    Subject row = courseSubjects.findById(subjectId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    if (!chapters.findBySubjectIdOrderBySortOrderAsc(subjectId).isEmpty()) {
      throw new ApiException(HttpStatus.CONFLICT, "Remove the chapters in this subject first");
    }
    courseSubjects.delete(row);
  }

  @Transactional
  public ChapterView addChapter(AuthenticatedUser user, UUID courseId, UpsertChapterRequest request) {
    requireStaffCourse(user, courseId);
    Subject subject = resolveCourseSubject(courseId, request.subjectId());
    requireActiveSubject(subject);
    CourseChapter chapter = new CourseChapter();
    chapter.setCourseId(courseId);
    chapter.setSubjectId(subject.getId());
    chapter.setTitle(request.title().trim());
    chapter.setDescription(blankToNull(request.description()));
    chapter.setSortOrder(request.sortOrder() == null
        ? chapters.findBySubjectIdOrderBySortOrderAsc(subject.getId()).size()
        : request.sortOrder());
    chapter.setActive(request.active() == null || request.active());
    chapters.save(chapter);
    return chapterView(chapter, List.of());
  }

  @Transactional
  public ChapterView updateChapter(AuthenticatedUser user, UUID chapterId, UpsertChapterRequest request) {
    CourseChapter chapter = chapters.findById(chapterId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    requireStaffCourse(user, chapter.getCourseId());
    chapter.setTitle(request.title().trim());
    chapter.setDescription(blankToNull(request.description()));
    if (request.subjectId() != null) {
      Subject subject = resolveCourseSubject(chapter.getCourseId(), request.subjectId());
      requireActiveSubject(subject);
      chapter.setSubjectId(subject.getId());
    }
    if (request.sortOrder() != null) {
      chapter.setSortOrder(request.sortOrder());
    }
    if (request.active() != null) {
      chapter.setActive(request.active());
    }
    chapters.save(chapter);
    return chapterView(chapter, List.of());
  }

  @Transactional
  public void deleteChapter(AuthenticatedUser user, UUID chapterId) {
    CourseChapter chapter = chapters.findById(chapterId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    requireStaffCourse(user, chapter.getCourseId());
    lessons.deleteByChapterId(chapterId);
    chapters.delete(chapter);
    refreshLectureCount(chapter.getCourseId());
  }

  @Transactional
  public LessonView addLesson(AuthenticatedUser user, UUID courseId, CreateLessonRequest request) {
    requireStaffCourseForUpload(user, courseId);
    return lessonView(saveLesson(user, courseId, request, null), true, null);
  }

  @Transactional
  public List<LessonView> bulkLessons(AuthenticatedUser user, UUID courseId, BulkLessonsRequest request) {
    requireStaffCourseForUpload(user, courseId);
    List<LessonView> saved = new ArrayList<>();
    for (CreateLessonRequest item : request.lessons()) {
      saved.add(lessonView(saveLesson(user, courseId, item, null), true, null));
    }
    return saved;
  }

  @Transactional
  public LessonView uploadLesson(
      AuthenticatedUser user,
      UUID courseId,
      UUID chapterId,
      String title,
      String description,
      String thumbnailUrl,
      boolean preview,
      boolean publish,
      MultipartFile file,
      MultipartFile thumbnail) {
    requireStaffCourseForUpload(user, courseId);
    if (file == null || file.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a video file");
    }
    String name = file.getOriginalFilename() == null ? "lesson.mp4" : file.getOriginalFilename();
    String key = "catalog/" + courseId + "/lessons/" + UUID.randomUUID() + "-" + name.replaceAll("[^a-zA-Z0-9._-]", "_");
    StoredObject stored;
    try (InputStream input = file.getInputStream()) {
      stored = storage.put(key, input, file.getSize(), file.getContentType() == null ? "video/mp4" : file.getContentType());
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the video");
    }
    String thumbRef = null;
    if (thumbnail != null && !thumbnail.isEmpty()) {
      thumbRef = storeLessonThumbnail(courseId, thumbnail);
    } else if (thumbnailUrl != null && !thumbnailUrl.isBlank()) {
      thumbRef = thumbnailUrl.trim();
    }
    CreateLessonRequest request = new CreateLessonRequest(
        chapterId,
        title == null || title.isBlank() ? name : title,
        description,
        "UPLOAD",
        null,
        thumbRef,
        null,
        null,
        preview,
        publish);
    return lessonView(saveLesson(user, courseId, request, stored.objectKey()), true, null);
  }

  @Transactional
  public LessonView registerMultipartLesson(
      AuthenticatedUser user,
      UUID courseId,
      UUID chapterId,
      String title,
      String description,
      boolean preview,
      boolean publish,
      String objectKey) {
    requireStaffCourseForUpload(user, courseId);
    CreateLessonRequest request = new CreateLessonRequest(
        chapterId,
        title == null || title.isBlank() ? "Uploaded video" : title.trim(),
        description,
        "UPLOAD",
        null,
        null,
        null,
        null,
        preview,
        publish);
    return lessonView(saveLesson(user, courseId, request, objectKey), true, null);
  }

  @Transactional
  public LessonView attachLessonThumbnail(AuthenticatedUser user, UUID lessonId, MultipartFile thumbnail) {
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    requireStaffCourse(user, lesson.getCourseId());
    if (thumbnail == null || thumbnail.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose an image");
    }
    lesson.setThumbnailUrl(storeLessonThumbnail(lesson.getCourseId(), thumbnail));
    return lessonView(lessons.save(lesson), true, null);
  }

  @Transactional
  public LessonView updateLesson(AuthenticatedUser user, UUID lessonId, CreateLessonRequest request) {
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    requireStaffCourse(user, lesson.getCourseId());
    if (request.chapterId() != null) {
      lesson.setChapterId(request.chapterId());
    }
    lesson.setTitle(request.title().trim());
    lesson.setDescription(blankToNull(request.description()));
    if (request.sourceType() != null && !request.sourceType().isBlank()) {
      lesson.setSourceType(request.sourceType().trim().toUpperCase(Locale.ROOT));
    }
    if (request.externalUrl() != null) {
      lesson.setExternalUrl(blankToNull(request.externalUrl()));
    }
    if (request.thumbnailUrl() != null) {
      lesson.setThumbnailUrl(blankToNull(request.thumbnailUrl()));
    }
    if (request.durationSeconds() != null) {
      lesson.setDurationSeconds(request.durationSeconds());
    }
    if (request.sequenceNo() != null) {
      lesson.setSequenceNo(request.sequenceNo());
    }
    if (request.preview() != null) {
      lesson.setPreview(request.preview());
    }
    if (Boolean.TRUE.equals(request.publish())) {
      lesson.setStatus("PUBLISHED");
      lesson.setPublishAt(Instant.now());
    }
    return lessonView(lessons.save(lesson), true, null);
  }

  @Transactional
  public void deleteLesson(AuthenticatedUser user, UUID lessonId) {
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    if (!user.role().isAdmin() && !user.id().equals(lesson.getCreatedBy())) {
      requireStaffCourse(user, lesson.getCourseId());
    } else if (!user.role().isAdmin()) {
      requireStaffCourse(user, lesson.getCourseId());
    }
    UUID courseId = lesson.getCourseId();
    lessons.delete(lesson);
    refreshLectureCount(courseId);
  }

  public PlayView play(AuthenticatedUser user, UUID lessonId) {
    AccessGuard.requireCoachingAccess(user);
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    Course course = access.requireCourse(lesson.getCourseId());
    boolean entitled = entitled(user, course);
    boolean previewOpen = lesson.isPreview() && "PUBLISHED".equals(lesson.getStatus());
    if (!entitled && !previewOpen && user.role() == Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Buy this course to watch the lecture");
    }
    if (!"PUBLISHED".equals(lesson.getStatus()) && user.role() == Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This lecture is not published");
    }
    String url;
    if ("UPLOAD".equals(lesson.getSourceType())) {
      url = storage.presignedGetUrl(lesson.getObjectKey(), Duration.ofMinutes(90))
          .orElseThrow(() -> new ApiException(HttpStatus.BAD_GATEWAY, "Could not create a play link"));
    } else {
      url = playbackUrl(lesson.getSourceType(), lesson.getExternalUrl());
    }
    LessonProgress mine = user.role() == Role.STUDENT
        ? progress.findByLessonIdAndStudentId(lessonId, user.id()).orElse(null)
        : null;
    return new PlayView(
        url,
        lesson.getSourceType(),
        lesson.getTitle(),
        entitled || previewOpen,
        lesson.getDurationSeconds(),
        lesson.getCourseId(),
        lesson.getChapterId(),
        lesson.getDescription(),
        mine != null && mine.isCompleted(),
        mine == null ? null : mine.getPositionSeconds());
  }

  @Transactional
  public LessonView saveProgress(AuthenticatedUser user, UUID lessonId, ProgressRequest request) {
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can save watch progress");
    }
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    Course course = access.requireCourse(lesson.getCourseId());
    access.requireActiveStudent(user, course);
    LessonProgress row = progress.findByLessonIdAndStudentId(lessonId, user.id()).orElseGet(LessonProgress::new);
    row.setLessonId(lessonId);
    row.setCourseId(course.getId());
    row.setStudentId(user.id());
    if (request.positionSeconds() != null) {
      row.setPositionSeconds(Math.max(0, request.positionSeconds()));
    }
    row.setCompleted(row.isCompleted() || Boolean.TRUE.equals(request.completed()));
    row.setUpdatedAt(Instant.now());
    progress.save(row);
    return lessonView(lesson, true, row);
  }

  public List<PurchaseRow> purchases(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<Course> visible = staffCourses(user);
    List<UUID> allowed = visible.stream().map(Course::getId).toList();
    List<Course> target = courseId == null ? visible : visible.stream().filter(course -> course.getId().equals(courseId)).toList();
    List<PurchaseRow> rows = new ArrayList<>();
    Map<UUID, String> titles = visible.stream().collect(Collectors.toMap(Course::getId, Course::getTitle, (a, b) -> a));
    for (Course course : target) {
      if (!allowed.contains(course.getId())) {
        continue;
      }
      for (Enrollment enrollment : enrollments.findByCourseId(course.getId())) {
        rows.add(new PurchaseRow(
            enrollment.getId(),
            course.getId(),
            titles.getOrDefault(course.getId(), course.getTitle()),
            enrollment.getStudentId(),
            enrollment.getEnrolledAt(),
            enrollment.getExpiresAt(),
            enrollment.getStatus() == null ? "ACTIVE" : enrollment.getStatus()));
      }
    }
    return rows;
  }

  private CourseLesson saveLesson(AuthenticatedUser user, UUID courseId, CreateLessonRequest request, String objectKey) {
    if (request.chapterId() != null) {
      CourseChapter chapter = chapters.findById(request.chapterId())
          .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
      if (!chapter.getCourseId().equals(courseId)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That chapter is not in this course");
      }
      if (chapter.getSubjectId() != null) {
        Subject subject = courseSubjects.findById(chapter.getSubjectId()).orElse(null);
        if (subject != null) {
          requireActiveSubject(subject);
        }
      }
    }
    String source = request.sourceType() == null || request.sourceType().isBlank()
        ? (objectKey == null ? "LINK" : "UPLOAD")
        : request.sourceType().trim().toUpperCase(Locale.ROOT);
    CourseLesson lesson = new CourseLesson();
    lesson.setCourseId(courseId);
    lesson.setChapterId(request.chapterId());
    lesson.setTitle(request.title().trim());
    lesson.setDescription(blankToNull(request.description()));
    lesson.setSourceType(source);
    lesson.setObjectKey(objectKey);
    lesson.setExternalUrl(blankToNull(request.externalUrl()));
    lesson.setThumbnailUrl(blankToNull(request.thumbnailUrl()));
    lesson.setDurationSeconds(request.durationSeconds());
    lesson.setSequenceNo(request.sequenceNo() == null ? lessons.findByCourseIdOrderBySequenceNoAsc(courseId).size() : request.sequenceNo());
    lesson.setPreview(Boolean.TRUE.equals(request.preview()));
    boolean publish = Boolean.TRUE.equals(request.publish());
    lesson.setStatus(publish ? "PUBLISHED" : "DRAFT");
    if (publish) {
      lesson.setPublishAt(Instant.now());
    }
    lesson.setCreatedBy(user.id());
    CourseLesson saved = lessons.save(lesson);
    refreshLectureCount(courseId);
    return saved;
  }

  private void refreshLectureCount(UUID courseId) {
    Course course = access.requireCourse(courseId);
    course.setLectureCount((int) lessons.countByCourseIdAndStatus(courseId, "PUBLISHED"));
    courses.save(course);
  }

  private List<Course> staffOrPublished(AuthenticatedUser user) {
    if (user.role().isAdmin() || user.role() == Role.TEACHER) {
      return staffCourses(user);
    }
    return courses.findByPublishedTrueOrderByStartAtAsc().stream()
        .filter(course -> course.getCatalogSubjectId() != null)
        .filter(course -> course.getApprovalStatus() == null || "APPROVED".equalsIgnoreCase(course.getApprovalStatus()))
        .toList();
  }

  private List<Course> staffCourses(AuthenticatedUser user) {
    List<Course> rows;
    if (user.role().isAdmin()) {
      rows = courses.findAllByOrderByCreatedAtDesc();
    } else {
      List<UUID> ids = teachers.findByTeacherId(user.id()).stream().map(CourseTeacher::getCourseId).distinct().toList();
      rows = ids.isEmpty() ? List.of() : courses.findByIdIn(ids);
    }
    return rows.stream().filter(course -> course.getCatalogSubjectId() != null).toList();
  }

  public void requireStaffCourseForUpload(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireTeacherOrAdmin(user);
    access.requireCourse(courseId);
  }

  public LessonView lessonViewForStaff(AuthenticatedUser user, UUID lessonId) {
    CourseLesson lesson = lessons.findById(lessonId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Video not found"));
    requireStaffCourse(user, lesson.getCourseId());
    return lessonView(lesson, true, progress.findByLessonIdAndStudentId(lessonId, user.id()).orElse(null));
  }

  private void requireStaffCourse(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireTeacherOrAdmin(user);
    access.requireManager(user, courseId);
  }

  private boolean entitled(AuthenticatedUser user, Course course) {
    AccessState state = access.stateFor(user, course);
    return state == AccessState.ACTIVE || user.role().isAdmin();
  }

  private boolean hasPreviewLesson(UUID courseId) {
    return lessons.findByCourseIdOrderBySequenceNoAsc(courseId).stream()
        .anyMatch(lesson -> lesson.isPreview() && "PUBLISHED".equals(lesson.getStatus()));
  }

  private static String lessonFileName(CourseLesson lesson) {
    String key = lesson.getObjectKey();
    if (key == null || key.isBlank()) {
      return lesson.getTitle();
    }
    int slash = Math.max(key.lastIndexOf('/'), key.lastIndexOf('\\'));
    return slash >= 0 && slash < key.length() - 1 ? key.substring(slash + 1) : key;
  }

  private boolean visibleLesson(AuthenticatedUser user, CourseLesson lesson, boolean entitled) {
    if (user.role().isAdmin() || user.role() == Role.TEACHER) {
      return true;
    }
    if (!"PUBLISHED".equals(lesson.getStatus())) {
      return false;
    }
    return entitled || lesson.isPreview();
  }

  private SubjectView subjectView(CatalogSubject row) {
    int courseCount = (int) courses.countByCatalogSubjectId(row.getId());
    int videos = courses.findByCatalogSubjectIdOrderByCreatedAtDesc(row.getId()).stream()
        .mapToInt(course -> (int) lessons.countByCourseId(course.getId()))
        .sum();
    return new SubjectView(row.getId(), row.getTitle(), row.getDescription(), row.getCode(), row.getSortOrder(), row.isPublished(), courseCount, videos);
  }

  private CatalogCourseCard card(AuthenticatedUser user, Course course) {
    CatalogSubject subject = course.getCatalogSubjectId() == null ? null : subjects.findById(course.getCatalogSubjectId()).orElse(null);
    AccessState state = access.stateFor(user, course);
    int chapterCount = (int) chapters.countByCourseId(course.getId());
    List<CourseLesson> lessonRows = lessons.findByCourseIdOrderBySequenceNoAsc(course.getId());
    int duration = lessonRows.stream().mapToInt(row -> row.getDurationSeconds() == null ? 0 : row.getDurationSeconds()).sum();
    boolean entitled = entitled(user, course);
    int lectureCount = user.role() == Role.STUDENT
        ? (int) lessonRows.stream()
            .filter(row -> "PUBLISHED".equals(row.getStatus()) && (entitled || row.isPreview()))
            .count()
        : lessonRows.size();
    int completedVideos = completedPublishedCount(user, course, lessonRows);
    return new CatalogCourseCard(
        course.getId(),
        course.getCatalogSubjectId(),
        subject == null ? null : subject.getTitle(),
        course.getTitle(),
        course.getDescription(),
        course.getBannerUrl(),
        course.getTeacherDisplayName(),
        course.getPriceInr(),
        course.getValidityDays(),
        chapterCount,
        lectureCount,
        duration,
        course.isPublished(),
        course.getApprovalStatus() == null ? "APPROVED" : course.getApprovalStatus(),
        state == AccessState.ACTIVE || state == AccessState.NOT_STARTED || state == AccessState.ENDED,
        course.isFree(),
        state.name(),
        progressPercent(completedVideos, lectureCount, user),
        completedVideos);
  }

  private int completedPublishedCount(AuthenticatedUser user, Course course, List<CourseLesson> lessonRows) {
    if (user.role() != Role.STUDENT) {
      return 0;
    }
    var publishedIds = lessonRows.stream()
        .filter(row -> "PUBLISHED".equals(row.getStatus()))
        .map(CourseLesson::getId)
        .collect(Collectors.toSet());
    if (publishedIds.isEmpty()) {
      return 0;
    }
    return (int) progress.findByCourseIdAndStudentId(course.getId(), user.id()).stream()
        .filter(LessonProgress::isCompleted)
        .map(LessonProgress::getLessonId)
        .filter(publishedIds::contains)
        .count();
  }

  private int progressPercent(int completedVideos, int lectureCount, AuthenticatedUser user) {
    if (user.role() != Role.STUDENT || lectureCount <= 0) {
      return 0;
    }
    return (int) Math.min(100, Math.round((completedVideos * 100.0) / lectureCount));
  }

  private String storeLessonThumbnail(UUID courseId, MultipartFile image) {
    String imageName = MaterialService.safeName(image.getOriginalFilename());
    int dot = imageName.lastIndexOf('.');
    String extension = dot < 0 ? "" : imageName.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!THUMBNAIL_EXTENSIONS.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, WebP, or GIF thumbnail");
    }
    String thumbKey =
        "catalog/" + courseId + "/thumbnails/" + UUID.randomUUID() + "-" + imageName.replaceAll("[^a-zA-Z0-9._-]", "_");
    try (InputStream input = image.getInputStream()) {
      String contentType = image.getContentType();
      if (contentType == null || contentType.isBlank()) {
        contentType = switch (extension) {
          case "png" -> "image/png";
          case "gif" -> "image/gif";
          case "webp" -> "image/webp";
          default -> "image/jpeg";
        };
      }
      storage.put(thumbKey, input, image.getSize(), contentType);
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the thumbnail");
    }
    return thumbKey;
  }

  private String resolveThumbnailUrl(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    String value = raw.trim();
    if (value.startsWith("http://") || value.startsWith("https://")) {
      return value;
    }
    return storage.presignedGetUrl(value, Duration.ofDays(7)).orElse(null);
  }

  private LessonView lessonView(CourseLesson lesson, boolean entitled, LessonProgress row) {
    boolean locked = !entitled && !lesson.isPreview();
    return new LessonView(
        lesson.getId(),
        lesson.getCourseId(),
        lesson.getChapterId(),
        lesson.getTitle(),
        lesson.getDescription(),
        lesson.getSourceType(),
        resolveThumbnailUrl(lesson.getThumbnailUrl()),
        lesson.getDurationSeconds(),
        lesson.getSequenceNo(),
        lesson.isPreview(),
        lesson.getStatus(),
        lesson.getPublishAt(),
        locked,
        row == null ? null : row.getPositionSeconds(),
        row != null && row.isCompleted());
  }

  private static String playbackUrl(String source, String raw) {
    if (raw == null || raw.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This lecture has no video link");
    }
    String url = raw.trim();
    if ("YOUTUBE".equals(source) || url.contains("youtube.com") || url.contains("youtu.be")) {
      String id = youtubeId(url);
      return id == null ? url : "https://www.youtube.com/embed/" + id;
    }
    if ("VIMEO".equals(source) || url.contains("vimeo.com")) {
      String id = url.replaceAll(".*/", "");
      return "https://player.vimeo.com/video/" + id;
    }
    return url;
  }

  private static String youtubeId(String url) {
    int v = url.indexOf("v=");
    if (v >= 0) {
      String id = url.substring(v + 2);
      int amp = id.indexOf('&');
      return amp < 0 ? id : id.substring(0, amp);
    }
    int slash = url.lastIndexOf('/');
    return slash < 0 ? null : url.substring(slash + 1);
  }

  private List<CourseSubjectView> courseSubjectViews(AuthenticatedUser user, UUID courseId, List<ChapterView> chapterViews) {
    Map<UUID, List<ChapterView>> bySubject = new LinkedHashMap<>();
    for (ChapterView chapter : chapterViews) {
      if (chapter.subjectId() == null) {
        continue;
      }
      bySubject.computeIfAbsent(chapter.subjectId(), ignored -> new ArrayList<>()).add(chapter);
    }
    List<CourseSubjectView> rows = new ArrayList<>();
    for (Subject subject : courseSubjects.findByCourseIdOrderBySortOrderAsc(courseId)) {
      if (user.role() == Role.STUDENT && !subject.isActive()) {
        continue;
      }
      if (user.role() == Role.TEACHER && !teacherCanViewSubject(user.id(), subject)) {
        continue;
      }
      List<ChapterView> items = bySubject.getOrDefault(subject.getId(), List.of());
      if (chapterViews.isEmpty()) {
        items = chapters.findBySubjectIdOrderBySortOrderAsc(subject.getId()).stream()
            .filter(chapter -> user.role() != Role.STUDENT || chapter.isActive())
            .map(chapter -> chapterView(chapter, List.of()))
            .toList();
      }
      rows.add(courseSubjectView(subject, items));
    }
    return rows;
  }

  private CourseSubjectView courseSubjectView(Subject subject, List<ChapterView> chapters) {
    return new CourseSubjectView(
        subject.getId(),
        subject.getCourseId(),
        subject.getTitle(),
        subject.getDescription(),
        resolveThumbnailUrl(subject.getImageUrl()),
        subject.getSortOrder(),
        subject.isActive(),
        chapters,
        subject.getCode());
  }

  private ChapterView chapterView(CourseChapter chapter, List<LessonView> items) {
    int videoCount = items.isEmpty()
        ? (int) lessons.findByChapterIdOrderBySequenceNoAsc(chapter.getId()).size()
        : items.size();
    return new ChapterView(
        chapter.getId(),
        chapter.getCourseId(),
        chapter.getTitle(),
        chapter.getDescription(),
        chapter.getSortOrder(),
        videoCount,
        items,
        chapter.getSubjectId(),
        chapter.isActive());
  }

  private SubjectManagementView subjectManagementView(Course course, Subject subject) {
    return new SubjectManagementView(
        subject.getId(),
        course.getId(),
        course.getTitle(),
        subject.getTitle(),
        subject.getCode(),
        subject.getDescription(),
        resolveThumbnailUrl(subject.getImageUrl()),
        subject.getSortOrder(),
        subject.isActive(),
        chapters.findBySubjectIdOrderBySortOrderAsc(subject.getId()).size());
  }

  private void requireUniqueSubjectTitle(UUID courseId, String title, UUID currentId) {
    boolean taken = currentId == null
        ? courseSubjects.existsByCourseIdAndTitleIgnoreCase(courseId, title)
        : courseSubjects.existsByCourseIdAndTitleIgnoreCaseAndIdNot(courseId, title, currentId);
    if (taken) {
      throw new ApiException(HttpStatus.CONFLICT, "A subject with this name already exists in the selected course");
    }
  }

  private void requireActiveSubject(Subject subject) {
    if (!subject.isActive()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This subject is inactive and cannot receive new content");
    }
  }

  private boolean teacherCanViewSubject(UUID teacherId, Subject subject) {
    for (CourseTeacher link : teachers.findByCourseId(subject.getCourseId())) {
      if (!teacherId.equals(link.getTeacherId())) {
        continue;
      }
      if (link.getSubjectId() == null || link.getSubjectId().equals(subject.getId())) {
        return true;
      }
    }
    return false;
  }

  private Subject resolveCourseSubject(UUID courseId, UUID subjectId) {
    if (subjectId != null) {
      Subject subject = courseSubjects.findById(subjectId)
          .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
      if (!courseId.equals(subject.getCourseId())) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That subject does not belong to the selected course");
      }
      return subject;
    }
    return courseSubjects.findByCourseIdOrderBySortOrderAsc(courseId).stream()
        .findFirst()
        .orElseGet(() -> ensureDefaultSubject(access.requireCourse(courseId), "General", null));
  }

  private Subject ensureDefaultSubject(Course course, String title, String description) {
    return courseSubjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
        .findFirst()
        .orElseGet(() -> {
          Subject row = new Subject();
          row.setCourseId(course.getId());
          row.setTitle(title == null || title.isBlank() ? "General" : title.trim());
          row.setDescription(blankToNull(description));
          row.setSortOrder(0);
          row.setActive(true);
          return courseSubjects.save(row);
        });
  }

  private static String blankToNull(String value) {
    if (value == null || value.isBlank()) {
      return null;
    }
    return value.trim();
  }

  /** Courses visible in admin/teacher course management. */
  public List<Course> managementCourseRows(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (user.role().isAdmin()) {
      return courses.findAllByOrderByCreatedAtDesc();
    }
    return staffCourses(user);
  }

  public LessonView staffLessonView(CourseLesson lesson) {
    return lessonView(lesson, true, null);
  }
}
