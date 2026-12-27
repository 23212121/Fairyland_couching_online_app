package com.fairyland.academic.service;

import com.fairyland.academic.domain.CatalogSubject;
import com.fairyland.academic.domain.CoachingAssignment;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.domain.CoachingAssignmentAttachment;
import com.fairyland.academic.domain.CoachingAssignmentSubmission;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.SectionSubjectTeacher;
import com.fairyland.academic.domain.StudentSubjectLink;
import com.fairyland.academic.dto.CoachingAssignmentDtos.AssignmentView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.CreateRequest;
import com.fairyland.academic.dto.CoachingAssignmentDtos.GradeRequest;
import com.fairyland.academic.dto.CoachingAssignmentDtos.ResultView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.StudentHome;
import com.fairyland.academic.dto.CoachingAssignmentDtos.StudentSummary;
import com.fairyland.academic.dto.CoachingAssignmentDtos.SubmissionView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.PdfUrlResponse;
import com.fairyland.academic.dto.CoachingAssignmentDtos.SubmitRequest;
import com.fairyland.academic.repo.CatalogSubjectRepository;
import com.fairyland.academic.repo.CoachingAssignmentAttachmentRepository;
import com.fairyland.academic.repo.CoachingAssignmentRepository;
import com.fairyland.academic.repo.CoachingAssignmentSubmissionRepository;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.SubjectRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.SectionSubjectTeacherRepository;
import com.fairyland.academic.repo.StudentSubjectLinkRepository;
import com.fairyland.academic.service.ClassCatalogService.TeacherAssignmentScope;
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
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CoachingAssignmentService {
  private static final String KIND_QUESTION = "QUESTION";
  private static final String KIND_ANSWER = "ANSWER";
  private static final String KIND_THUMBNAIL = "THUMBNAIL";
  private static final Duration PDF_URL_EXPIRY = Duration.ofHours(6);
  private static final Set<String> THUMBNAIL_EXTENSIONS = Set.of("jpg", "jpeg", "png", "gif", "webp");
  private static final long THUMBNAIL_MAX_BYTES = 5L * 1024 * 1024;

  private final CoachingAssignmentRepository assignments;
  private final CoachingAssignmentSubmissionRepository submissions;
  private final CoachingAssignmentAttachmentRepository attachmentFiles;
  private final ObjectStorage storage;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionEnrollmentRepository enrollments;
  private final SectionSubjectTeacherRepository subjectTeachers;
  private final StudentSubjectLinkRepository studentSubjectLinks;
  private final ClassCatalogService catalog;
  private final IdentityClient identity;
  private final CourseRepository courses;
  private final CatalogSubjectRepository catalogSubjects;
  private final EnrollmentRepository courseEnrollments;
  private final CourseTeacherRepository courseTeachers;
  private final SubjectRepository courseSubjects;
  private final CourseChapterRepository chapters;
  private final AccessService access;

  public CoachingAssignmentService(
      CoachingAssignmentRepository assignments,
      CoachingAssignmentSubmissionRepository submissions,
      CoachingAssignmentAttachmentRepository attachmentFiles,
      @Qualifier("documentObjectStorage") ObjectStorage storage,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionEnrollmentRepository enrollments,
      SectionSubjectTeacherRepository subjectTeachers,
      StudentSubjectLinkRepository studentSubjectLinks,
      ClassCatalogService catalog,
      IdentityClient identity,
      CourseRepository courses,
      CatalogSubjectRepository catalogSubjects,
      EnrollmentRepository courseEnrollments,
      CourseTeacherRepository courseTeachers,
      SubjectRepository courseSubjects,
      CourseChapterRepository chapters,
      AccessService access) {
    this.assignments = assignments;
    this.submissions = submissions;
    this.attachmentFiles = attachmentFiles;
    this.storage = storage;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.enrollments = enrollments;
    this.subjectTeachers = subjectTeachers;
    this.studentSubjectLinks = studentSubjectLinks;
    this.catalog = catalog;
    this.identity = identity;
    this.courses = courses;
    this.catalogSubjects = catalogSubjects;
    this.courseEnrollments = courseEnrollments;
    this.courseTeachers = courseTeachers;
    this.courseSubjects = courseSubjects;
    this.chapters = chapters;
    this.access = access;
  }

  public List<AssignmentView> list(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    return visibleAssignments(user).stream().map(row -> toView(row, user)).toList();
  }

  public StudentHome studentHome(AuthenticatedUser user) {
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This summary is for students");
    }
    List<AssignmentView> rows = list(user);
    int pending = 0;
    int submitted = 0;
    int results = 0;
    for (AssignmentView row : rows) {
      String status = row.myStatus() == null ? "PENDING" : row.myStatus();
      if ("EVALUATED".equals(status)) {
        results++;
      } else if ("SUBMITTED".equals(status)) {
        submitted++;
      } else {
        pending++;
      }
    }
    return new StudentHome(new StudentSummary(rows.size(), pending, submitted, results), rows);
  }

  public AssignmentView detail(AuthenticatedUser user, UUID id) {
    AccessGuard.requireCoachingAccess(user);
    CoachingAssignment row = requireVisible(user, id);
    if (user.role() == Role.STUDENT) {
      markViewed(user, row);
    }
    return toView(row, user);
  }

  @Transactional
  public AssignmentView create(AuthenticatedUser user, CreateRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    CoachingAssignment saved = assignments.save(persistNew(user, request));
    seedPending(saved);
    return toView(saved, user);
  }

  @Transactional
  public AssignmentView createWithQuestionPdf(
      AuthenticatedUser user, CreateRequest request, MultipartFile questionPdf, MultipartFile thumbnail) {
    requirePdf(questionPdf, "Question PDF");
    if (thumbnail != null && !thumbnail.isEmpty()) {
      requireThumbnail(thumbnail);
    }
    CoachingAssignment saved = assignments.save(persistNew(user, request));
    seedPending(saved);
    saveQuestionPdf(saved, questionPdf, user.id());
    if (thumbnail != null && !thumbnail.isEmpty()) {
      saveThumbnail(saved, thumbnail, user.id());
    }
    return toView(saved, user);
  }

  @Transactional
  public AssignmentView publish(AuthenticatedUser user, UUID id) {
    AccessGuard.requireTeacherOrAdmin(user);
    CoachingAssignment row = requireManage(user, id);
    if (attachmentFiles.findByAssignmentIdAndKind(id, KIND_QUESTION).isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Attach the assignment question PDF before publishing");
    }
    row.setStatus("PUBLISHED");
    CoachingAssignment saved = assignments.save(row);
    seedPending(saved);
    return toView(saved, user);
  }

  @Transactional
  public AssignmentView submit(AuthenticatedUser user, UUID id, SubmitRequest request) {
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can submit an assignment");
    }
    CoachingAssignment row = requireVisible(user, id);
    if (!"PUBLISHED".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This assignment is not open");
    }
    CoachingAssignmentSubmission submission = submissionFor(row.getId(), user.id());
    if ("EVALUATED".equals(submission.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This assignment is already evaluated");
    }
    String answer = request.answerText() == null ? "" : request.answerText().trim();
    if (answer.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Upload your answer PDF to submit");
    }
    submission.setAnswerText(answer);
    submission.setStatus("SUBMITTED");
    submission.setSubmittedAt(Instant.now());
    if (submission.getViewedAt() == null) {
      submission.setViewedAt(Instant.now());
    }
    submissions.save(submission);
    return toView(row, user);
  }

  @Transactional
  public AssignmentView submitAnswerPdf(AuthenticatedUser user, UUID id, MultipartFile answerPdf) {
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can submit an assignment");
    }
    requirePdf(answerPdf, "Answer PDF");
    CoachingAssignment row = requireVisible(user, id);
    if (!"PUBLISHED".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This assignment is not open");
    }
    CoachingAssignmentSubmission submission = submissionFor(row.getId(), user.id());
    if ("EVALUATED".equals(submission.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This assignment is already evaluated");
    }
    submission.setStatus("SUBMITTED");
    submission.setSubmittedAt(Instant.now());
    if (submission.getViewedAt() == null) {
      submission.setViewedAt(Instant.now());
    }
    CoachingAssignmentSubmission saved = submissions.save(submission);
    saveAnswerPdf(row, saved, answerPdf, user.id());
    return toView(row, user);
  }

  public PdfUrlResponse questionPdfUrl(AuthenticatedUser user, UUID assignmentId) {
    CoachingAssignment row = requireVisible(user, assignmentId);
    CoachingAssignmentAttachment file = attachmentFiles.findByAssignmentIdAndKind(assignmentId, KIND_QUESTION)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "This assignment has no question PDF"));
    return presigned(file);
  }

  public PdfUrlResponse answerPdfUrl(AuthenticatedUser user, UUID assignmentId, UUID studentUserId) {
    CoachingAssignment row = requireVisible(user, assignmentId);
    UUID targetStudent = studentUserId == null ? user.id() : studentUserId;
    if (!targetStudent.equals(user.id())) {
      requireManage(user, assignmentId);
    } else if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a student to open their answer PDF");
    }
    CoachingAssignmentSubmission submission = submissions
        .findByAssignmentIdAndStudentUserId(assignmentId, targetStudent)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "No submission from this student"));
    CoachingAssignmentAttachment file = attachmentFiles.findBySubmissionIdAndKind(submission.getId(), KIND_ANSWER)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "This student has not uploaded an answer PDF"));
    return presigned(file);
  }

  public List<SubmissionView> submissions(AuthenticatedUser user, UUID assignmentId) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (assignmentId != null) {
      CoachingAssignment row = requireManage(user, assignmentId);
      seedPending(row);
      return submissions.findByAssignmentIdOrderByCreatedAtAsc(assignmentId).stream()
          .map(item -> toSubmission(item, row))
          .toList();
    }
    List<SubmissionView> rows = new ArrayList<>();
    for (CoachingAssignment row : visibleAssignments(user)) {
      seedPending(row);
      for (CoachingAssignmentSubmission item : submissions.findByAssignmentIdOrderByCreatedAtAsc(row.getId())) {
        rows.add(toSubmission(item, row));
      }
    }
    rows.sort(Comparator.comparing(SubmissionView::submittedAt, Comparator.nullsLast(Comparator.reverseOrder())));
    return rows;
  }

  public List<ResultView> results(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    List<ResultView> rows = new ArrayList<>();
    if (user.role() == Role.STUDENT) {
      for (CoachingAssignment row : visibleAssignments(user)) {
        submissions.findByAssignmentIdAndStudentUserId(row.getId(), user.id())
            .filter(item -> "EVALUATED".equals(item.getStatus()))
            .ifPresent(item -> rows.add(toResult(row, item)));
      }
      return rows;
    }
    for (CoachingAssignment row : visibleAssignments(user)) {
      for (CoachingAssignmentSubmission item : submissions.findByAssignmentIdOrderByCreatedAtAsc(row.getId())) {
        if ("EVALUATED".equals(item.getStatus())) {
          rows.add(toResult(row, item));
        }
      }
    }
    rows.sort(Comparator.comparing(ResultView::gradedAt, Comparator.nullsLast(Comparator.reverseOrder())));
    return rows;
  }

  @Transactional
  public SubmissionView grade(AuthenticatedUser user, UUID assignmentId, UUID studentUserId, GradeRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    CoachingAssignment row = requireManage(user, assignmentId);
    if (request.marks() < 0 || request.marks() > row.getMaxMarks()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Marks must be between 0 and " + row.getMaxMarks());
    }
    CoachingAssignmentSubmission submission = submissions
        .findByAssignmentIdAndStudentUserId(assignmentId, studentUserId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "No submission from this student"));
    if (!"SUBMITTED".equals(submission.getStatus()) && !"EVALUATED".equals(submission.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This student has not submitted yet");
    }
    submission.setMarks(request.marks());
    submission.setFeedback(clean(request.feedback()));
    submission.setStatus("EVALUATED");
    submission.setGradedAt(Instant.now());
    return toSubmission(submissions.save(submission), row);
  }

  private List<CoachingAssignment> visibleAssignments(AuthenticatedUser user) {
    if (user.role().isAdmin()) {
      return assignments.findAllByOrderByCreatedAtDesc();
    }
    if (user.role() == Role.TEACHER) {
      TeacherAssignmentScope scope = catalog.assignmentScope(user);
      Map<UUID, CoachingAssignment> unique = new LinkedHashMap<>();
      for (CoachingAssignment row : assignments.findByTeacherIdOrderByDueAtAsc(user.id())) {
        unique.put(row.getId(), row);
      }
      for (CoachingAssignment row : assignments.findByCreatedByOrderByCreatedAtDesc(user.id())) {
        unique.put(row.getId(), row);
      }
      if (!scope.sectionIds().isEmpty()) {
        for (CoachingAssignment row : assignments.findBySectionIdInOrderByDueAtAsc(scope.sectionIds())) {
          if (row.getSubjectId() == null
              || scope.subjectIds().isEmpty()
              || scope.allowsSubject(row.getSubjectId())) {
            unique.put(row.getId(), row);
          }
        }
      }
      List<UUID> teacherCourseIds = courseTeachers.findByTeacherId(user.id()).stream()
          .map(CourseTeacher::getCourseId)
          .distinct()
          .toList();
      if (!teacherCourseIds.isEmpty()) {
        for (CoachingAssignment row : assignments.findByCourseIdInOrderByDueAtAsc(teacherCourseIds)) {
          unique.put(row.getId(), row);
        }
      }
      return unique.values().stream()
          .sorted(Comparator.comparing(CoachingAssignment::getCreatedAt, Comparator.nullsLast(Comparator.reverseOrder())))
          .toList();
    }
    Map<UUID, CoachingAssignment> unique = new LinkedHashMap<>();
    Set<UUID> sectionIds = studentSectionIds(user.id());
    if (!sectionIds.isEmpty()) {
      for (CoachingAssignment row : assignments.findBySectionIdInOrderByDueAtAsc(sectionIds)) {
        if (row.getCourseId() == null
            && "PUBLISHED".equals(row.getStatus())
            && studentCanAccessAssignment(user, row)) {
          unique.put(row.getId(), row);
        }
      }
    }
    for (CoachingAssignment row : assignments.findAllByOrderByCreatedAtDesc()) {
      if (row.getCourseId() != null
          && "PUBLISHED".equals(row.getStatus())
          && studentCanAccessAssignment(user, row)) {
        unique.put(row.getId(), row);
      }
    }
    return unique.values().stream()
        .sorted(Comparator.comparing(CoachingAssignment::getDueAt, Comparator.nullsLast(Comparator.naturalOrder())))
        .toList();
  }

  private CoachingAssignment requireVisible(AuthenticatedUser user, UUID id) {
    CoachingAssignment row = assignments.findById(id)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Assignment not found"));
    boolean visible = visibleAssignments(user).stream().anyMatch(item -> item.getId().equals(id));
    if (!visible) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This assignment is not available to you");
    }
    return row;
  }

  private CoachingAssignment requireManage(AuthenticatedUser user, UUID id) {
    CoachingAssignment row = assignments.findById(id)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Assignment not found"));
    if (user.role().isAdmin()) {
      return row;
    }
    if (user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a teacher or administrator can do that");
    }
    if (user.id().equals(row.getTeacherId()) || user.id().equals(row.getCreatedBy())) {
      return row;
    }
    if (row.getCourseId() != null && courseTeachers.existsByCourseIdAndTeacherId(row.getCourseId(), user.id())) {
      return row;
    }
    TeacherAssignmentScope scope = catalog.assignmentScope(user);
    if (row.getSectionId() != null && scope.allowsSection(row.getSectionId())) {
      return row;
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "You can only manage assignments for your courses");
  }

  private void seedPending(CoachingAssignment row) {
    if (row.getCourseId() != null) {
      Course course = courses.findById(row.getCourseId()).orElse(null);
      if (course == null) {
        return;
      }
      Instant now = Instant.now();
      for (Enrollment enrollment : courseEnrollments.findByCourseId(course.getId())) {
        if (!AccessService.grantsContent(enrollment) || !access.enrollmentActive(course, enrollment, now)) {
          continue;
        }
        submissions.findByAssignmentIdAndStudentUserId(row.getId(), enrollment.getStudentId()).orElseGet(() -> {
          CoachingAssignmentSubmission created = new CoachingAssignmentSubmission();
          created.setAssignmentId(row.getId());
          created.setStudentUserId(enrollment.getStudentId());
          created.setStatus("PENDING");
          return submissions.save(created);
        });
      }
      return;
    }
    if (row.getSectionId() == null) {
      return;
    }
    for (SectionEnrollment enrollment : enrollments.findBySectionIdAndStatus(row.getSectionId(), "ACTIVE")) {
      if (!studentCanAccessSubject(enrollment.getStudentUserId(), row.getSubjectId(), row.getSectionId())) {
        continue;
      }
      submissions.findByAssignmentIdAndStudentUserId(row.getId(), enrollment.getStudentUserId()).orElseGet(() -> {
        CoachingAssignmentSubmission created = new CoachingAssignmentSubmission();
        created.setAssignmentId(row.getId());
        created.setStudentUserId(enrollment.getStudentUserId());
        created.setStatus("PENDING");
        return submissions.save(created);
      });
    }
  }

  private void markViewed(AuthenticatedUser user, CoachingAssignment row) {
    CoachingAssignmentSubmission submission = submissionFor(row.getId(), user.id());
    if (submission.getViewedAt() == null) {
      submission.setViewedAt(Instant.now());
      submissions.save(submission);
    }
  }

  private CoachingAssignmentSubmission submissionFor(UUID assignmentId, UUID studentUserId) {
    return submissions.findByAssignmentIdAndStudentUserId(assignmentId, studentUserId).orElseGet(() -> {
      CoachingAssignmentSubmission created = new CoachingAssignmentSubmission();
      created.setAssignmentId(assignmentId);
      created.setStudentUserId(studentUserId);
      created.setStatus("PENDING");
      return submissions.save(created);
    });
  }

  private AssignmentView toView(CoachingAssignment row, AuthenticatedUser user) {
    SchoolGradeClass grade = row.getClassId() == null ? null : classes.findById(row.getClassId()).orElse(null);
    SchoolGradeSection section = row.getSectionId() == null ? null : sections.findById(row.getSectionId()).orElse(null);
    SchoolGradeSubject subject = row.getSubjectId() == null ? null : subjects.findById(row.getSubjectId()).orElse(null);
    Course course = row.getCourseId() == null ? null : courses.findById(row.getCourseId()).orElse(null);
    CatalogSubject catalogSubject = row.getCatalogSubjectId() == null
        ? null
        : catalogSubjects.findById(row.getCatalogSubjectId()).orElse(null);
    Subject courseSubject = row.getSubjectId() == null ? null : courseSubjects.findById(row.getSubjectId()).orElse(null);
    CourseChapter chapter = row.getChapterId() == null ? null : chapters.findById(row.getChapterId()).orElse(null);
    String subjectName = courseSubject != null
        ? courseSubject.getTitle()
        : (catalogSubject != null
            ? catalogSubject.getTitle()
            : (subject == null ? null : subject.getSubjectName()));
    List<CoachingAssignmentSubmission> items = submissions.findByAssignmentIdOrderByCreatedAtAsc(row.getId());
    int assigned = assignedCount(row);
    int clicked = 0;
    int passed = 0;
    int failed = 0;
    int needsReview = 0;
    for (CoachingAssignmentSubmission item : items) {
      if (item.getViewedAt() != null) clicked++;
      if ("SUBMITTED".equals(item.getStatus())) needsReview++;
      if ("EVALUATED".equals(item.getStatus()) && item.getMarks() != null) {
        if (item.getMarks() >= row.getPassMarks()) passed++;
        else failed++;
      }
    }
    String myStatus = null;
    String myAnswer = null;
    Integer myMarks = null;
    String myFeedback = null;
    CoachingAssignmentAttachment questionPdf = attachmentFiles.findByAssignmentIdAndKind(row.getId(), KIND_QUESTION).orElse(null);
    String questionPdfFileName = questionPdf == null ? null : questionPdf.getFileName();
    String questionPdfUrl = questionPdf == null ? null : presignUrl(questionPdf);
    CoachingAssignmentAttachment thumbnail = attachmentFiles.findByAssignmentIdAndKind(row.getId(), KIND_THUMBNAIL).orElse(null);
    String thumbnailFileName = thumbnail == null ? null : thumbnail.getFileName();
    String thumbnailUrl = thumbnail == null ? null : presignUrl(thumbnail);
    String myAnswerPdfFileName = null;
    String myAnswerPdfUrl = null;
    if (user.role() == Role.STUDENT) {
      CoachingAssignmentSubmission mine = submissions
          .findByAssignmentIdAndStudentUserId(row.getId(), user.id())
          .orElse(null);
      myStatus = mine == null ? "PENDING" : mine.getStatus();
      myAnswer = mine == null ? null : mine.getAnswerText();
      myMarks = mine == null ? null : mine.getMarks();
      myFeedback = mine == null ? null : mine.getFeedback();
      if (mine != null) {
        CoachingAssignmentAttachment answerPdf =
            attachmentFiles.findBySubmissionIdAndKind(mine.getId(), KIND_ANSWER).orElse(null);
        if (answerPdf != null) {
          myAnswerPdfFileName = answerPdf.getFileName();
          myAnswerPdfUrl = presignUrl(answerPdf);
        }
      }
    }
    return new AssignmentView(
        row.getId(),
        row.getTitle(),
        row.getInstructions(),
        row.getClassId(),
        grade == null ? null : grade.getName(),
        row.getSectionId(),
        batchName(section),
        row.getSubjectId(),
        subjectName,
        row.getCourseId(),
        course == null ? null : course.getTitle(),
        row.getCatalogSubjectId(),
        row.getTeacherId(),
        userName(row.getTeacherId(), "Teacher"),
        row.getMaxMarks(),
        row.getPassMarks(),
        row.getDueAt(),
        row.getStatus(),
        row.getCreatedAt(),
        assigned,
        clicked,
        passed,
        failed,
        needsReview,
        myStatus,
        myAnswer,
        myMarks,
        myFeedback,
        questionPdfFileName,
        questionPdfUrl,
        thumbnailFileName,
        thumbnailUrl,
        myAnswerPdfFileName,
        myAnswerPdfUrl,
        row.getChapterId(),
        chapter == null ? null : chapter.getTitle());
  }

  private SubmissionView toSubmission(CoachingAssignmentSubmission item, CoachingAssignment row) {
    CoachingAssignmentAttachment answerPdf =
        attachmentFiles.findBySubmissionIdAndKind(item.getId(), KIND_ANSWER).orElse(null);
    return new SubmissionView(
        item.getId(),
        item.getAssignmentId(),
        row.getTitle(),
        item.getStudentUserId(),
        userName(item.getStudentUserId(), "Student"),
        item.getAnswerText(),
        item.getStatus(),
        item.getMarks(),
        item.getFeedback(),
        item.getViewedAt(),
        item.getSubmittedAt(),
        item.getGradedAt(),
        answerPdf == null ? null : answerPdf.getFileName(),
        answerPdf == null ? null : presignUrl(answerPdf));
  }

  private ResultView toResult(CoachingAssignment row, CoachingAssignmentSubmission item) {
    SchoolGradeSection section = row.getSectionId() == null ? null : sections.findById(row.getSectionId()).orElse(null);
    SchoolGradeSubject subject = row.getSubjectId() == null ? null : subjects.findById(row.getSubjectId()).orElse(null);
    Course course = row.getCourseId() == null ? null : courses.findById(row.getCourseId()).orElse(null);
    CatalogSubject catalogSubject = row.getCatalogSubjectId() == null
        ? null
        : catalogSubjects.findById(row.getCatalogSubjectId()).orElse(null);
    Subject courseSubject = row.getSubjectId() == null ? null : courseSubjects.findById(row.getSubjectId()).orElse(null);
    String subjectName = courseSubject != null
        ? courseSubject.getTitle()
        : (catalogSubject != null
            ? catalogSubject.getTitle()
            : (subject == null ? null : subject.getSubjectName()));
    String outcome = item.getMarks() != null && item.getMarks() >= row.getPassMarks() ? "PASS" : "FAIL";
    return new ResultView(
        row.getId(),
        row.getTitle(),
        batchName(section),
        subjectName,
        course == null ? null : course.getTitle(),
        userName(row.getTeacherId(), "Teacher"),
        userName(item.getStudentUserId(), "Student"),
        item.getStudentUserId(),
        item.getMarks(),
        row.getMaxMarks(),
        outcome,
        item.getFeedback(),
        item.getGradedAt());
  }

  private int assignedCount(CoachingAssignment row) {
    if (row.getCourseId() != null) {
      Course course = courses.findById(row.getCourseId()).orElse(null);
      if (course == null) {
        return 0;
      }
      Instant now = Instant.now();
      int count = 0;
      for (Enrollment enrollment : courseEnrollments.findByCourseId(course.getId())) {
        if (AccessService.grantsContent(enrollment) && access.enrollmentActive(course, enrollment, now)) {
          count++;
        }
      }
      return count;
    }
    if (row.getSectionId() == null) {
      return 0;
    }
    int count = 0;
    for (SectionEnrollment enrollment : enrollments.findBySectionIdAndStatus(row.getSectionId(), "ACTIVE")) {
      if (studentCanAccessSubject(enrollment.getStudentUserId(), row.getSubjectId(), row.getSectionId())) {
        count++;
      }
    }
    return count;
  }

  private boolean studentCanAccessAssignment(AuthenticatedUser user, CoachingAssignment row) {
    if (row.getCourseId() != null) {
      Course course = courses.findById(row.getCourseId()).orElse(null);
      return course != null && access.stateFor(user, course) == AccessState.ACTIVE;
    }
    return studentCanAccessSubject(user.id(), row.getSubjectId(), row.getSectionId());
  }

  private boolean studentCanAccessSubject(UUID studentUserId, UUID subjectId, UUID sectionId) {
    if (subjectId == null) {
      return true;
    }
    List<StudentSubjectLink> links =
        studentSubjectLinks.findByStudentUserIdAndStatusOrderByAssignedAtDesc(studentUserId, "ACTIVE");
    if (!links.isEmpty()) {
      return links.stream().anyMatch(link -> subjectId.equals(link.getSubjectId()));
    }
    if (sectionId != null) {
      for (SectionSubjectTeacher link : subjectTeachers.findBySectionId(sectionId)) {
        if (subjectId.equals(link.getSubjectId())) {
          return true;
        }
      }
    }
    SchoolGradeSubject subject = subjects.findById(subjectId).orElse(null);
    if (subject == null) {
      return false;
    }
    for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(studentUserId, "ACTIVE")) {
      SchoolGradeSection section = sections.findById(enrollment.getSectionId()).orElse(null);
      if (section != null && subject.getClassId().equals(section.getClassId())) {
        return true;
      }
    }
    return false;
  }

  private Set<UUID> studentSectionIds(UUID studentUserId) {
    Set<UUID> ids = new HashSet<>();
    for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(studentUserId, "ACTIVE")) {
      ids.add(enrollment.getSectionId());
    }
    return ids;
  }

  private String batchName(SchoolGradeSection section) {
    if (section == null) return null;
    if (section.getDisplayName() != null && !section.getDisplayName().isBlank()) {
      return section.getDisplayName();
    }
    return section.getName();
  }

  private String userName(UUID userId, String fallback) {
    try {
      UserInfo info = identity.user(userId);
      if (info.fullName() != null && !info.fullName().isBlank()) {
        return info.fullName();
      }
      return info.email() == null ? fallback : info.email();
    } catch (RuntimeException ex) {
      return fallback;
    }
  }

  private static String clean(String value) {
    return value == null ? "" : value.trim();
  }

  private CoachingAssignment persistNew(
      AuthenticatedUser user,
      CreateRequest request,
      SchoolGradeClass grade,
      SchoolGradeSection section,
      UUID teacherId) {
    int maxMarks = request.maxMarks() == null || request.maxMarks() < 1 ? 50 : request.maxMarks();
    int passMarks = request.passMarks() == null ? Math.max(1, maxMarks / 2) : request.passMarks();
    if (passMarks > maxMarks) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Pass marks cannot be higher than max marks");
    }
    CoachingAssignment row = new CoachingAssignment();
    row.setTitle(request.title().trim());
    row.setInstructions(clean(request.instructions()));
    row.setClassId(grade.getId());
    row.setSectionId(section.getId());
    row.setSubjectId(request.subjectId());
    row.setTeacherId(teacherId);
    row.setMaxMarks(maxMarks);
    row.setPassMarks(passMarks);
    row.setDueAt(request.dueAt());
    row.setStatus("PUBLISHED");
    row.setCreatedBy(user.id());
    return row;
  }

  private CoachingAssignment persistNew(AuthenticatedUser user, CreateRequest request) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (request.courseId() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course for this assignment");
    }
    Course course = courses.findById(request.courseId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Course not found"));
    Subject courseSubject = resolveCourseSubject(course, request.subjectId(), request.catalogSubjectId());
    if (!courseSubject.isActive()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This subject is inactive and cannot receive new content");
    }
    if (request.chapterId() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a chapter title");
    }
    CourseChapter chapter = chapters.findById(request.chapterId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    if (!course.getId().equals(chapter.getCourseId())
        || (chapter.getSubjectId() != null && !courseSubject.getId().equals(chapter.getSubjectId()))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That chapter does not belong to the selected subject");
    }
    access.requireManager(user, course.getId());
    UUID teacherId = request.teacherId();
    if (user.role() == Role.TEACHER) {
      teacherId = user.id();
    } else if (teacherId == null) {
      teacherId = courseTeachers.findByCourseId(course.getId()).stream()
          .map(CourseTeacher::getTeacherId)
          .findFirst()
          .orElse(course.getCreatedBy());
    }
    if (teacherId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a teacher for this assignment");
    }
    int maxMarks = request.maxMarks() == null || request.maxMarks() < 1 ? 50 : request.maxMarks();
    int passMarks = request.passMarks() == null ? Math.max(1, maxMarks / 2) : request.passMarks();
    if (passMarks > maxMarks) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Pass marks cannot be higher than max marks");
    }
    CoachingAssignment row = new CoachingAssignment();
    row.setTitle(chapter.getTitle());
    row.setInstructions(clean(request.instructions()));
    row.setCourseId(course.getId());
    row.setSubjectId(courseSubject.getId());
    row.setCatalogSubjectId(course.getCatalogSubjectId());
    row.setChapterId(chapter.getId());
    row.setTeacherId(teacherId);
    row.setMaxMarks(maxMarks);
    row.setPassMarks(passMarks);
    row.setDueAt(request.dueAt());
    row.setStatus("PUBLISHED");
    row.setCreatedBy(user.id());
    return row;
  }

  private Subject resolveCourseSubject(Course course, UUID subjectId, UUID catalogSubjectId) {
    if (subjectId != null) {
      Subject subject = courseSubjects.findById(subjectId).orElse(null);
      if (subject != null) {
        if (!course.getId().equals(subject.getCourseId())) {
          throw new ApiException(HttpStatus.BAD_REQUEST, "That subject does not belong to the selected course");
        }
        return subject;
      }
    }
    if (catalogSubjectId != null) {
      Subject byId = courseSubjects.findById(catalogSubjectId).orElse(null);
      if (byId != null && course.getId().equals(byId.getCourseId())) {
        return byId;
      }
    }
    return courseSubjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
        .findFirst()
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Choose a subject for this assignment"));
  }

  private void saveQuestionPdf(CoachingAssignment row, MultipartFile file, UUID uploadedBy) {
    StoredObject stored = storePdf(
        "coaching/assignments/" + row.getId() + "/question/" + UUID.randomUUID() + "-" + safePdfName(file),
        file);
    CoachingAssignmentAttachment attachment = attachmentFiles.findByAssignmentIdAndKind(row.getId(), KIND_QUESTION)
        .orElseGet(CoachingAssignmentAttachment::new);
    fillAttachment(
        attachment,
        row.getId(),
        null,
        KIND_QUESTION,
        safePdfName(file),
        pdfContentType(file),
        file.getSize(),
        stored,
        uploadedBy);
    attachmentFiles.save(attachment);
  }

  private void saveThumbnail(CoachingAssignment row, MultipartFile file, UUID uploadedBy) {
    String fileName = safeThumbnailName(file);
    String contentType = thumbnailContentType(file, fileName);
    StoredObject stored = storeFile(
        "coaching/assignments/" + row.getId() + "/thumbnail/" + UUID.randomUUID() + "-" + fileName,
        file,
        contentType,
        "Could not store the thumbnail");
    CoachingAssignmentAttachment attachment = attachmentFiles.findByAssignmentIdAndKind(row.getId(), KIND_THUMBNAIL)
        .orElseGet(CoachingAssignmentAttachment::new);
    fillAttachment(
        attachment,
        row.getId(),
        null,
        KIND_THUMBNAIL,
        fileName,
        contentType,
        file.getSize(),
        stored,
        uploadedBy);
    attachmentFiles.save(attachment);
  }

  private void saveAnswerPdf(
      CoachingAssignment row, CoachingAssignmentSubmission submission, MultipartFile file, UUID uploadedBy) {
    StoredObject stored = storePdf(
        "coaching/assignments/" + row.getId() + "/answers/" + submission.getStudentUserId() + "/"
            + UUID.randomUUID()
            + "-"
            + safePdfName(file),
        file);
    CoachingAssignmentAttachment attachment = attachmentFiles.findBySubmissionIdAndKind(submission.getId(), KIND_ANSWER)
        .orElseGet(CoachingAssignmentAttachment::new);
    fillAttachment(
        attachment,
        row.getId(),
        submission.getId(),
        KIND_ANSWER,
        safePdfName(file),
        pdfContentType(file),
        file.getSize(),
        stored,
        uploadedBy);
    attachmentFiles.save(attachment);
  }

  private void fillAttachment(
      CoachingAssignmentAttachment attachment,
      UUID assignmentId,
      UUID submissionId,
      String kind,
      String fileName,
      String contentType,
      long sizeBytes,
      StoredObject stored,
      UUID uploadedBy) {
    attachment.setAssignmentId(assignmentId);
    attachment.setSubmissionId(submissionId);
    attachment.setKind(kind);
    attachment.setFileName(fileName);
    attachment.setContentType(contentType);
    attachment.setSizeBytes(sizeBytes);
    attachment.setBucket(stored.bucket());
    attachment.setObjectKey(stored.objectKey());
    attachment.setS3Location(stored.s3Location());
    attachment.setUploadedBy(uploadedBy);
  }

  private StoredObject storePdf(String key, MultipartFile file) {
    return storeFile(key, file, pdfContentType(file), "Could not store the PDF");
  }

  private StoredObject storeFile(String key, MultipartFile file, String contentType, String failureMessage) {
    try (InputStream input = file.getInputStream()) {
      return storage.put(key, input, file.getSize(), contentType);
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, failureMessage);
    }
  }

  private PdfUrlResponse presigned(CoachingAssignmentAttachment file) {
    String url = presignUrl(file);
    if (url == null) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not open this PDF");
    }
    return new PdfUrlResponse(url, file.getFileName(), file.getContentType());
  }

  private String presignUrl(CoachingAssignmentAttachment file) {
    return storage.presignedGetUrl(file.getObjectKey(), PDF_URL_EXPIRY).orElse(null);
  }

  private static void requirePdf(MultipartFile file, String label) {
    if (file == null || file.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, label + " is required");
    }
    if (!isPdf(file)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a PDF file");
    }
  }

  private static void requireThumbnail(MultipartFile file) {
    if (file.getSize() > THUMBNAIL_MAX_BYTES) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Thumbnail must be 5 MB or smaller");
    }
    String extension = thumbnailExtension(file);
    if (!THUMBNAIL_EXTENSIONS.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, WebP, or GIF thumbnail");
    }
  }

  private static String safeThumbnailName(MultipartFile file) {
    String name = MaterialService.safeName(file.getOriginalFilename()).replaceAll("[^a-zA-Z0-9._-]", "_");
    return name.isBlank() ? "thumbnail.jpg" : name;
  }

  private static String thumbnailExtension(MultipartFile file) {
    String name = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase();
    int dot = name.lastIndexOf('.');
    if (dot >= 0 && dot < name.length() - 1) {
      return name.substring(dot + 1);
    }
    String contentType = file.getContentType() == null ? "" : file.getContentType().toLowerCase();
    if (contentType.contains("png")) return "png";
    if (contentType.contains("gif")) return "gif";
    if (contentType.contains("webp")) return "webp";
    if (contentType.contains("jpeg") || contentType.contains("jpg")) return "jpg";
    return "";
  }

  private static String thumbnailContentType(MultipartFile file, String fileName) {
    String contentType = file.getContentType();
    if (contentType != null && contentType.toLowerCase().startsWith("image/")) {
      return contentType;
    }
    String extension = thumbnailExtension(file);
    if (extension.isEmpty()) {
      int dot = fileName.lastIndexOf('.');
      extension = dot < 0 ? "" : fileName.substring(dot + 1).toLowerCase();
    }
    return switch (extension) {
      case "png" -> "image/png";
      case "gif" -> "image/gif";
      case "webp" -> "image/webp";
      default -> "image/jpeg";
    };
  }

  private static boolean isPdf(MultipartFile file) {
    String contentType = file.getContentType();
    if (contentType != null && contentType.toLowerCase().contains("pdf")) {
      return true;
    }
    String name = file.getOriginalFilename();
    return name != null && name.toLowerCase().endsWith(".pdf");
  }

  private static String safePdfName(MultipartFile file) {
    return MaterialService.safeName(file.getOriginalFilename());
  }

  private static String pdfContentType(MultipartFile file) {
    if (isPdf(file)) {
      return "application/pdf";
    }
    return file.getContentType() == null || file.getContentType().isBlank()
        ? "application/pdf"
        : file.getContentType();
  }
}
