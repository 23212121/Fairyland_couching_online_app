package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.CourseChapter;
import com.fairyland.academic.domain.CoursePricingPlan;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.domain.EnrollmentAudit;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.AssignTeacherRequest;
import com.fairyland.academic.dto.AcademicDtos.CourseDetail;
import com.fairyland.academic.dto.AcademicDtos.CourseLibraryResponse;
import com.fairyland.academic.dto.AcademicDtos.CoursePricingView;
import com.fairyland.academic.dto.AcademicDtos.CourseSummary;
import com.fairyland.academic.dto.AcademicDtos.EnrollmentView;
import com.fairyland.common.dto.InternalDtos.CourseQuote;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.FairylandProperties;
import com.fairyland.academic.dto.AcademicDtos.PricingPlanRequest;
import com.fairyland.academic.dto.AcademicDtos.PricingPlanView;
import com.fairyland.academic.dto.AcademicDtos.SubjectResponse;
import com.fairyland.academic.dto.AcademicDtos.TeacherAssignmentResponse;
import com.fairyland.academic.dto.AcademicDtos.UpsertCourseRequest;
import com.fairyland.academic.dto.AcademicDtos.UpsertSubjectRequest;
import com.fairyland.academic.repo.CourseChapterRepository;
import com.fairyland.academic.repo.CoursePricingPlanRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentAuditRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.MaterialRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SubjectRepository;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CourseService {
  private final CourseRepository courses;
  private final SubjectRepository subjects;
  private final CourseChapterRepository chapters;
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final MaterialRepository materials;
  private final CoursePricingPlanRepository pricingPlans;
  private final AccessService access;
  private final IdentityClient identity;
  private final EnrollmentAuditRepository enrollmentAudits;
  private final FairylandProperties properties;
  private final SchoolGradeSubjectRepository gradeSubjects;
  private final SchoolGradeClassRepository gradeClasses;

  @Autowired
  public CourseService(
      CourseRepository courses,
      SubjectRepository subjects,
      CourseChapterRepository chapters,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      MaterialRepository materials,
      CoursePricingPlanRepository pricingPlans,
      AccessService access,
      IdentityClient identity,
      EnrollmentAuditRepository enrollmentAudits,
      FairylandProperties properties,
      SchoolGradeSubjectRepository gradeSubjects,
      SchoolGradeClassRepository gradeClasses) {
    this.courses = courses;
    this.subjects = subjects;
    this.chapters = chapters;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.materials = materials;
    this.pricingPlans = pricingPlans;
    this.access = access;
    this.identity = identity;
    this.enrollmentAudits = enrollmentAudits;
    this.properties = properties;
    this.gradeSubjects = gradeSubjects;
    this.gradeClasses = gradeClasses;
  }

  public List<CourseSummary> list(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    List<Course> found;
    if (user.role().isAdmin()) {
      found = courses.findAllByOrderByCreatedAtDesc();
    } else if (user.role() == Role.TEACHER) {
      found = loadAssigned(user.id());
    } else {
      found = courses.findByPublishedTrueOrderByStartAtAsc();
    }
    return found.stream().map(course -> summary(user, course)).toList();
  }

  public CourseLibraryResponse library(AuthenticatedUser user) {
    List<CourseSummary> cards = list(user);
    return new CourseLibraryResponse(
        cards.stream().filter(item -> "PURCHASED".equals(item.libraryGroup())).toList(),
        cards.stream().filter(item -> "FREE".equals(item.libraryGroup())).toList(),
        cards.stream().filter(item -> "EXPLORE".equals(item.libraryGroup())).toList(),
        cards.stream().filter(item -> "EXPIRED".equals(item.libraryGroup())).toList(),
        cards.stream().filter(item -> "UPCOMING".equals(item.marketplaceTab())).toList(),
        cards);
  }

  public List<CourseSummary> mine(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    if (user.role().isAdmin()) {
      return list(user);
    }
    if (user.role() == Role.TEACHER) {
      return loadAssigned(user.id()).stream().map(course -> summary(user, course)).toList();
    }
    List<UUID> ids = enrollments.findByStudentId(user.id()).stream().map(item -> item.getCourseId()).toList();
    if (ids.isEmpty()) {
      return List.of();
    }
    return courses.findByIdIn(ids).stream()
        .sorted(Comparator.comparing(Course::getStartAt))
        .map(course -> summary(user, course))
        .toList();
  }

  public CourseDetail get(AuthenticatedUser user, UUID id) {
    Course course = access.requireCourse(id);
    AccessState state = access.stateFor(user, course);
    if (user.role() == Role.STUDENT && !course.isPublished() && !state.enrolled()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Course not found");
    }
    if (user.role() == Role.TEACHER && state == AccessState.NOT_ASSIGNED && !course.isPublished()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Course not found");
    }
    return detail(user, course);
  }

  @Transactional
  public CourseDetail create(AuthenticatedUser user, UpsertCourseRequest request) {
    AccessGuard.requireAdmin(user);
    Course course = new Course();
    apply(course, request);
    course.setCreatedBy(user.id());
    courses.save(course);
    replacePlans(course, request);
    assignTeachers(user, course.getId(), request.assignedTeacherId(), request.assignedTeacherIds());
    ensureStarterContent(course);
    return detail(user, course);
  }

  @Transactional
  public CourseDetail update(AuthenticatedUser user, UUID id, UpsertCourseRequest request) {
    AccessGuard.requireAdmin(user);
    Course course = access.requireCourse(id);
    apply(course, request);
    Course saved = courses.save(course);
    replacePlans(saved, request);
    assignTeachers(user, saved.getId(), request.assignedTeacherId(), request.assignedTeacherIds());
    return detail(user, saved);
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    if (enrollments.countByCourseId(id) > 0) {
      throw new ApiException(HttpStatus.CONFLICT, "Unpublish a course that already has students");
    }
    materials.deleteByCourseId(id);
    teachers.deleteByCourseId(id);
    subjects.deleteByCourseId(id);
    pricingPlans.deleteByCourseId(id);
    courses.deleteById(id);
  }

  @Transactional
  public SubjectResponse addSubject(AuthenticatedUser user, UUID courseId, UpsertSubjectRequest request) {
    access.requireManager(user, courseId);
    access.requireCourse(courseId);
    String title = request.title().trim();
    if (subjects.existsByCourseIdAndTitleIgnoreCase(courseId, title)) {
      throw new ApiException(HttpStatus.CONFLICT, "A subject with this name already exists in the selected course");
    }
    Subject subject = new Subject();
    subject.setCourseId(courseId);
    subject.setTitle(title);
    subject.setDescription(clean(request.description()));
    subject.setSortOrder(subjects.findByCourseIdOrderBySortOrderAsc(courseId).size());
    subjects.save(subject);
    return subjectResponse(subject, false, List.of());
  }

  @Transactional
  public SubjectResponse updateSubject(AuthenticatedUser user, UUID subjectId, UpsertSubjectRequest request) {
    Subject subject = requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    String title = request.title().trim();
    if (subjects.existsByCourseIdAndTitleIgnoreCaseAndIdNot(subject.getCourseId(), title, subject.getId())) {
      throw new ApiException(HttpStatus.CONFLICT, "A subject with this name already exists in the selected course");
    }
    subject.setTitle(title);
    subject.setDescription(clean(request.description()));
    return subjectResponse(subjects.save(subject), false, List.of());
  }

  @Transactional
  public void deleteSubject(AuthenticatedUser user, UUID subjectId) {
    Subject subject = requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    materials.deleteBySubjectId(subjectId);
    teachers.deleteBySubjectId(subjectId);
    subjects.delete(subject);
  }

  public Subject requireSubject(UUID id) {
    return subjects.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
  }

  /**
   * Accepts either a course {@link Subject} id or a school/coaching batch subject
   * ({@link SchoolGradeSubject}) id and returns the course subject used by live classes.
   */
  @Transactional
  public SubjectInfo resolveSubjectForLiveScheduling(UUID subjectOrGradeId, UUID createdBy) {
    return subjects.findById(subjectOrGradeId)
        .map(row -> {
          Course course = access.requireCourse(row.getCourseId());
          return new SubjectInfo(
              row.getId(), course.getId(), row.getTitle(), course.getTitle(), course.getStartAt(), course.getEndAt());
        })
        .orElseGet(() -> fromGradeCatalogSubject(subjectOrGradeId, createdBy));
  }

  private SubjectInfo fromGradeCatalogSubject(UUID gradeSubjectId, UUID createdBy) {
    SchoolGradeSubject grade = gradeSubjects.findById(gradeSubjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    SchoolGradeClass batch = gradeClasses.findById(grade.getClassId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Batch not found"));
    Course course = findOrCreateBatchLiveCourse(batch, createdBy);
    Subject row = subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
        .filter(item -> item.getTitle().equalsIgnoreCase(grade.getSubjectName()))
        .findFirst()
        .orElseGet(() -> createLinkedCourseSubject(course, grade));
    return new SubjectInfo(
        row.getId(), course.getId(), row.getTitle(), course.getTitle(), course.getStartAt(), course.getEndAt());
  }

  private Course findOrCreateBatchLiveCourse(SchoolGradeClass batch, UUID createdBy) {
    String batchName = batch.getName() == null ? "" : batch.getName().trim();
    for (Course course : courses.findAllByOrderByCreatedAtDesc()) {
      if (batchName.isEmpty()) {
        continue;
      }
      if (batchName.equalsIgnoreCase(course.getClassName()) || batchName.equalsIgnoreCase(course.getTitle())) {
        return course;
      }
    }
    if (createdBy == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Cannot create course link without a host user");
    }
    Instant now = Instant.now();
    Course course = new Course();
    course.setTitle(batchName.isEmpty() ? "Coaching batch" : batchName);
    course.setClassName(batchName.isEmpty() ? null : batchName);
    course.setDescription("Live classes for batch " + course.getTitle());
    course.setPriceInr(BigDecimal.ZERO);
    course.setFree(true);
    course.setPublished(true);
    course.setStartAt(now.minus(Duration.ofDays(30)));
    course.setEndAt(now.plus(Duration.ofDays(3650)));
    course.setCreatedBy(createdBy);
    return courses.save(course);
  }

  private Subject createLinkedCourseSubject(Course course, SchoolGradeSubject grade) {
    Subject row = new Subject();
    row.setCourseId(course.getId());
    row.setTitle(grade.getSubjectName().trim());
    row.setDescription(grade.getDescription());
    row.setSortOrder(subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).size());
    return subjects.save(row);
  }

  public SubjectResponse subject(AuthenticatedUser user, UUID id) {
    Subject subject = requireSubject(id);
    Course course = access.requireCourse(subject.getCourseId());
    AccessState state = access.stateFor(user, course);
    boolean locked = user.role() == Role.STUDENT && state != AccessState.ACTIVE;
    if (user.role() == Role.STUDENT && !state.enrolled() && !course.isPublished()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Subject not found");
    }
    if (user.role() == Role.TEACHER && state != AccessState.ACTIVE) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You are not assigned to this course");
    }
    return subjectResponse(subject, locked, List.of());
  }

  private void ensureStarterContent(Course course) {
    if (!subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).isEmpty()) {
      return;
    }
    Subject subject = new Subject();
    subject.setCourseId(course.getId());
    subject.setTitle(course.getTitle());
    subject.setDescription(course.getDescription());
    subject.setSortOrder(0);
    subject.setActive(true);
    subjects.save(subject);
    CourseChapter chapter = new CourseChapter();
    chapter.setCourseId(course.getId());
    chapter.setSubjectId(subject.getId());
    chapter.setTitle(course.getTitle());
    chapter.setDescription(course.getDescription());
    chapter.setSortOrder(0);
    chapter.setActive(true);
    chapters.save(chapter);
  }

  private void assignTeachers(AuthenticatedUser user, UUID courseId, UUID assignedTeacherId, List<UUID> assignedTeacherIds) {
    LinkedHashSet<UUID> ids = new LinkedHashSet<>();
    if (assignedTeacherIds != null) {
      ids.addAll(assignedTeacherIds);
    }
    if (assignedTeacherId != null) {
      ids.add(assignedTeacherId);
    }
    for (UUID teacherId : ids) {
      if (teacherId == null) continue;
      if (teachers.existsByCourseIdAndTeacherIdAndSubjectIdIsNull(courseId, teacherId)) continue;
      assign(user, courseId, new AssignTeacherRequest(teacherId, null));
    }
  }

  @Transactional
  public TeacherAssignmentResponse assign(AuthenticatedUser user, UUID courseId, AssignTeacherRequest request) {
    AccessGuard.requireAdmin(user);
    access.requireCourse(courseId);
    if (request.subjectId() != null) {
      Subject subject = requireSubject(request.subjectId());
      if (!subject.getCourseId().equals(courseId)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That subject is not in this course");
      }
    }
    UserInfo teacher = identity.user(request.teacherId());
    if (teacher.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a teacher account");
    }
    boolean exists = request.subjectId() == null
        ? teachers.existsByCourseIdAndTeacherIdAndSubjectIdIsNull(courseId, request.teacherId())
        : teachers.existsByCourseIdAndTeacherIdAndSubjectId(courseId, request.teacherId(), request.subjectId());
    if (exists) {
      throw new ApiException(HttpStatus.CONFLICT, "That teacher is already assigned");
    }
    CourseTeacher row = new CourseTeacher();
    row.setCourseId(courseId);
    row.setTeacherId(request.teacherId());
    row.setSubjectId(request.subjectId());
    teachers.save(row);
    return new TeacherAssignmentResponse(row.getId(), row.getTeacherId(), row.getSubjectId());
  }

  @Transactional
  public void unassign(AuthenticatedUser user, UUID courseId, UUID teacherId, UUID subjectId) {
    AccessGuard.requireAdmin(user);
    if (subjectId == null) {
      teachers.deleteByCourseIdAndTeacherIdAndSubjectIdIsNull(courseId, teacherId);
    } else {
      teachers.deleteByCourseIdAndTeacherIdAndSubjectId(courseId, teacherId, subjectId);
    }
  }

  private List<Course> loadAssigned(UUID teacherId) {
    LinkedHashSet<UUID> ids = new LinkedHashSet<>();
    teachers.findByTeacherId(teacherId).forEach(row -> ids.add(row.getCourseId()));
    if (ids.isEmpty()) {
      return List.of();
    }
    return courses.findByIdIn(ids).stream()
        .sorted(Comparator.comparing(Course::getCreatedAt).reversed())
        .toList();
  }

  private void apply(Course course, UpsertCourseRequest request) {
    boolean creating = course.getCreatedAt() == null;
    boolean free = request.free() != null ? request.free() : creating ? false : course.isFree();
    BigDecimal listPrice = request.priceInr() == null ? BigDecimal.ZERO : request.priceInr();
    BigDecimal payable = listPrice;
    boolean discount = Boolean.TRUE.equals(request.discountEnabled()) && !free;
    if (discount && request.discountedPriceInr() != null) {
      payable = request.discountedPriceInr();
    }
    if (free) {
      payable = BigDecimal.ZERO;
      listPrice = listPrice.compareTo(BigDecimal.ZERO) > 0 ? listPrice : BigDecimal.ZERO;
    } else if (payable.compareTo(BigDecimal.ONE) < 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Price must be at least 1 INR");
    }
    if (!request.endAt().isAfter(request.startAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Course end must be after the start");
    }
    boolean lifetime = free || (request.lifetime() != null ? request.lifetime() : creating ? false : course.isLifetime());
    Integer months = request.validityMonths() != null
        ? request.validityMonths()
        : creating ? null : course.getValidityMonths();
    Integer days = request.validityDays();
    if (days == null && months != null) {
      days = months * 30;
    }
    if (days == null && !creating) {
      days = course.getValidityDays();
    }
    course.setTitle(request.title().trim());
    course.setDescription(clean(request.description()));
    course.setPriceInr(payable);
    course.setListPriceInr(listPrice);
    course.setFree(free);
    course.setDiscountEnabled(discount);
    course.setLifetime(lifetime);
    course.setValidityMonths(lifetime ? null : months);
    course.setValidityDays(lifetime ? null : days);
    if (request.className() != null || creating) {
      course.setClassName(clean(request.className()));
    }
    if (request.sectionName() != null || creating) {
      course.setSectionName(clean(request.sectionName()));
    }
    if (request.subjectCode() != null || creating) {
      course.setSubjectCode(clean(request.subjectCode()));
    }
    course.setStartAt(request.startAt());
    course.setEndAt(request.endAt());
    course.setPublished(request.published());
    if (request.bannerUrl() != null || creating) {
      course.setBannerUrl(clean(request.bannerUrl()));
    }
    if (request.language() != null || creating) {
      course.setLanguage(request.language() == null || request.language().isBlank() ? "English" : request.language().trim());
    }
    if (request.objectives() != null || creating) {
      course.setObjectives(clean(request.objectives()));
    }
    if (request.liveClassesPerWeek() != null || creating) {
      course.setLiveClassesPerWeek(request.liveClassesPerWeek());
    }
    if (request.lectureCount() != null || creating) {
      course.setLectureCount(request.lectureCount());
    }
    if (request.durationLabel() != null || creating) {
      course.setDurationLabel(clean(request.durationLabel()));
    }
    if (request.teacherDisplayName() != null || creating) {
      course.setTeacherDisplayName(clean(request.teacherDisplayName()));
    }
    if (request.catalogSectionId() != null || creating) {
      course.setCatalogSectionId(request.catalogSectionId());
    }
  }

  private void replacePlans(Course course, UpsertCourseRequest request) {
    if (request.pricingPlans() == null) {
      return;
    }
    pricingPlans.deleteByCourseId(course.getId());
    if (request.pricingPlans().isEmpty() || course.isFree()) {
      return;
    }
    for (PricingPlanRequest plan : request.pricingPlans()) {
      if (plan.amountInr() == null || plan.validityDays() == null || plan.validityDays() <= 0) {
        continue;
      }
      CoursePricingPlan row = new CoursePricingPlan();
      row.setCourseId(course.getId());
      row.setName(plan.name() == null || plan.name().isBlank() ? plan.validityDays() + " Days" : plan.name().trim());
      row.setAmountInr(plan.amountInr());
      row.setValidityDays(plan.validityDays());
      row.setRecommended(Boolean.TRUE.equals(plan.recommended()));
      pricingPlans.save(row);
    }
  }

  private List<PricingPlanView> plansOf(UUID courseId) {
    return pricingPlans.findByCourseIdOrderByValidityDaysAsc(courseId).stream()
        .map(row -> new PricingPlanView(row.getId(), row.getName(), row.getAmountInr(), row.getValidityDays(), row.isRecommended()))
        .toList();
  }

  public CourseQuote quote(UUID courseId, UUID planId) {
    Course course = access.requireCourse(courseId);
    if (planId != null) {
      CoursePricingPlan plan = pricingPlans.findById(planId)
          .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Pricing plan not found"));
      if (!plan.getCourseId().equals(courseId)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That plan does not belong to this course");
      }
      return new CourseQuote(
          course.getId(),
          course.getTitle(),
          course.isPublished(),
          course.isFree(),
          course.getStartAt(),
          course.getEndAt(),
          plan.getId(),
          plan.getName(),
          plan.getAmountInr(),
          plan.getValidityDays());
    }
    return new CourseQuote(
        course.getId(),
        course.getTitle(),
        course.isPublished(),
        course.isFree(),
        course.getStartAt(),
        course.getEndAt(),
        null,
        course.isLifetime() ? "Lifetime" : (course.getValidityDays() == null ? "Course access" : course.getValidityDays() + " days"),
        course.getPriceInr(),
        course.getValidityDays());
  }

  public CoursePricingView pricing(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireCoachingAccess(user);
    Course course = access.requireCourse(courseId);
    BigDecimal list = course.getListPriceInr() == null || course.getListPriceInr().compareTo(BigDecimal.ZERO) <= 0
        ? course.getPriceInr()
        : course.getListPriceInr();
    BigDecimal payable = course.getPriceInr() == null ? BigDecimal.ZERO : course.getPriceInr();
    BigDecimal discount = list.subtract(payable).max(BigDecimal.ZERO);
    boolean razorpay = properties.razorpayConfigured();
    List<String> options = new ArrayList<>();
    if (razorpay) {
      options.add("RAZORPAY");
    }
    options.add("UPI");
    return new CoursePricingView(
        course.getId(),
        course.getTitle(),
        list,
        discount,
        payable,
        course.getValidityDays(),
        course.isFree(),
        razorpay,
        true,
        properties.getUpi().getVpa(),
        properties.getUpi().getMerchantName(),
        properties.getUpi().getInstructions(),
        options,
        "Renewal starts a new validity window from the date payment is verified. Previous videos and history stay on your account.");
  }

  @Transactional
  public EnrollmentView enrollFree(AuthenticatedUser user, UUID courseId) {
    AccessGuard.requireCoachingAccess(user);
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can enroll");
    }
    Course course = access.requireCourse(courseId);
    if (!course.isPublished()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course is not open for enrollment");
    }
    if (!course.isFree() && (course.getPriceInr() == null || course.getPriceInr().compareTo(BigDecimal.ZERO) > 0)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course requires payment");
    }
    Enrollment enrollment = enrollments.findByCourseIdAndStudentId(courseId, user.id()).orElseGet(Enrollment::new);
    enrollment.setCourseId(courseId);
    enrollment.setStudentId(user.id());
    enrollment.setStatus("ACTIVE");
    enrollment.setActivatedAt(Instant.now());
    enrollment.setExpiresAt(EnrollmentListener.expiry(course));
    enrollments.save(enrollment);
    audit(enrollment.getId(), user.id(), "FREE_ENROLL", "Free course activated");
    return toEnrollmentView(user, enrollment, course);
  }

  public List<EnrollmentView> myEnrollments(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can view purchased courses");
    }
    return enrollments.findByStudentId(user.id()).stream()
        .sorted(Comparator.comparing(Enrollment::getEnrolledAt).reversed())
        .map(row -> {
          Course course = courses.findById(row.getCourseId()).orElse(null);
          return course == null ? null : toEnrollmentView(user, row, course);
        })
        .filter(item -> item != null)
        .toList();
  }

  public EnrollmentView enrollment(AuthenticatedUser user, UUID enrollmentId) {
    AccessGuard.requireCoachingAccess(user);
    Enrollment enrollment = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    if (user.role() == Role.STUDENT && !enrollment.getStudentId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "That enrollment belongs to another student");
    }
    if (user.role() == Role.TEACHER) {
      access.requireManager(user, enrollment.getCourseId());
    }
    Course course = access.requireCourse(enrollment.getCourseId());
    return toEnrollmentView(user, enrollment, course);
  }

  @Transactional
  public EnrollmentView setEnrollmentStatus(AuthenticatedUser user, UUID enrollmentId, String status, String remarks) {
    AccessGuard.requireAdmin(user);
    Enrollment enrollment = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    String next = status == null ? "" : status.trim().toUpperCase();
    if (!List.of("ACTIVE", "EXPIRED", "CANCELLED", "REFUNDED").contains(next)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Unsupported enrollment status");
    }
    enrollment.setStatus(next);
    if ("ACTIVE".equals(next) && enrollment.getActivatedAt() == null) {
      enrollment.setActivatedAt(Instant.now());
    }
    enrollments.save(enrollment);
    audit(enrollment.getId(), user.id(), "ADMIN_" + next, remarks);
    Course course = access.requireCourse(enrollment.getCourseId());
    return toEnrollmentView(user, enrollment, course);
  }

  @Transactional
  public EnrollmentView extend(AuthenticatedUser user, UUID enrollmentId, int extraDays, String remarks) {
    AccessGuard.requireAdmin(user);
    if (extraDays <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Extra days must be positive");
    }
    Enrollment enrollment = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    Instant base = enrollment.getExpiresAt() != null && enrollment.getExpiresAt().isAfter(Instant.now())
        ? enrollment.getExpiresAt()
        : Instant.now();
    enrollment.setExpiresAt(base.plus(extraDays, java.time.temporal.ChronoUnit.DAYS));
    enrollment.setStatus("ACTIVE");
    enrollments.save(enrollment);
    audit(enrollment.getId(), user.id(), "EXTEND", extraDays + " days. " + (remarks == null ? "" : remarks));
    return toEnrollmentView(user, enrollment, access.requireCourse(enrollment.getCourseId()));
  }

  private CourseSummary summary(AuthenticatedUser user, Course course) {
    AccessState state = access.stateFor(user, course);
    Enrollment enrollment = user.role() == Role.STUDENT
        ? enrollments.findByCourseIdAndStudentId(course.getId(), user.id()).orElse(null)
        : null;
    Long daysLeft = daysLeft(course, enrollment, state);
    String enrollmentStatus = enrollmentStatus(course, enrollment, state);
    BigDecimal list = course.getListPriceInr() == null || course.getListPriceInr().compareTo(BigDecimal.ZERO) <= 0
        ? course.getPriceInr()
        : course.getListPriceInr();
    BigDecimal payable = course.getPriceInr() == null ? BigDecimal.ZERO : course.getPriceInr();
    int lectures = course.getLectureCount() != null ? course.getLectureCount() : (int) materials.countByCourseId(course.getId());
    boolean contentEnrolled = state.enrolled() || (course.isFree() && state == AccessState.ACTIVE) || AccessService.isPending(enrollment);
    return new CourseSummary(
        course.getId(),
        course.getTitle(),
        course.getDescription(),
        course.getPriceInr(),
        course.getStartAt(),
        course.getEndAt(),
        course.isPublished(),
        state.name(),
        contentEnrolled || (course.isFree() && state == AccessState.ACTIVE),
        relation(user, state),
        course.isFree(),
        course.isLifetime(),
        course.getValidityDays(),
        daysLeft,
        course.getClassName(),
        libraryGroup(user, course, state, enrollment),
        plansOf(course.getId()),
        course.getBannerUrl(),
        teacherName(course),
        course.getSubjectCode(),
        lectures,
        course.getLiveClassesPerWeek(),
        course.getDurationLabel(),
        list,
        list.subtract(payable).max(BigDecimal.ZERO),
        course.isDiscountEnabled(),
        enrollmentStatus,
        enrollment == null ? null : enrollment.getActivatedAt(),
        enrollment == null ? null : enrollment.getExpiresAt(),
        marketplaceTab(user, course, state, enrollment));
  }

  private CourseDetail detail(AuthenticatedUser user, Course course) {
    CourseSummary card = summary(user, course);
    boolean studentLocked = user.role() == Role.STUDENT && !card.enrolled() && !course.isFree();
    boolean hideFolders = studentLocked;
    List<SubjectResponse> folder = hideFolders
        ? List.of()
        : subjects.findByCourseIdOrderBySortOrderAsc(course.getId()).stream()
            .map(subject -> subjectResponse(subject, studentLocked && !course.isFree(), List.of()))
            .toList();
    List<TeacherAssignmentResponse> assigned = teachers.findByCourseId(course.getId()).stream()
        .map(row -> new TeacherAssignmentResponse(row.getId(), row.getTeacherId(), row.getSubjectId()))
        .toList();
    return new CourseDetail(
        card.id(),
        card.title(),
        card.description(),
        card.priceInr(),
        card.startAt(),
        card.endAt(),
        card.published(),
        card.access(),
        card.enrolled(),
        card.relation(),
        folder,
        user.role() == Role.STUDENT ? List.of() : assigned,
        course.isFree(),
        course.isLifetime(),
        course.isDiscountEnabled(),
        course.getListPriceInr(),
        course.getValidityMonths(),
        course.getValidityDays(),
        card.daysLeft(),
        course.getClassName(),
        course.getSectionName(),
        course.getSubjectCode(),
        course.getCatalogSectionId(),
        card.libraryGroup(),
        card.plans(),
        card.bannerUrl(),
        card.teacherName(),
        card.lectureCount(),
        card.liveClassesPerWeek(),
        card.durationLabel(),
        course.getLanguage() == null || course.getLanguage().isBlank() ? "English" : course.getLanguage(),
        course.getObjectives(),
        course.isStudyMaterialsIncluded(),
        course.isAssignmentsIncluded(),
        card.discountAmount(),
        card.enrollmentStatus(),
        card.activationDate(),
        card.expiryDate(),
        card.marketplaceTab(),
        learningPoints(course),
        scheduleLabel(course));
  }

  private static String libraryGroup(AuthenticatedUser user, Course course, AccessState state, Enrollment enrollment) {
    if (user.role() != Role.STUDENT) {
      return "CATALOG";
    }
    if (AccessService.isPending(enrollment)) {
      return "PURCHASED";
    }
    if (course.isFree()) {
      return "FREE";
    }
    if (state == AccessState.ACTIVE || state == AccessState.NOT_STARTED) {
      return "PURCHASED";
    }
    if (state == AccessState.ENDED || "EXPIRED".equalsIgnoreCase(enrollment == null ? "" : enrollment.getStatus())) {
      return "EXPIRED";
    }
    return "EXPLORE";
  }

  private static String marketplaceTab(AuthenticatedUser user, Course course, AccessState state, Enrollment enrollment) {
    if (user.role() != Role.STUDENT) {
      return "ALL";
    }
    if (AccessService.isPending(enrollment)) {
      return "PURCHASED";
    }
    if (state == AccessState.ENDED || "EXPIRED".equalsIgnoreCase(enrollment == null ? "" : enrollment.getStatus())) {
      return "EXPIRED";
    }
    if (course.isFree()) {
      return "FREE";
    }
    if (state == AccessState.ACTIVE || state == AccessState.NOT_STARTED) {
      return "PURCHASED";
    }
    if (course.getStartAt() != null && Instant.now().isBefore(course.getStartAt())) {
      return "UPCOMING";
    }
    return course.isFree() ? "FREE" : "PAID";
  }

  private static Long daysLeft(Course course, Enrollment enrollment, AccessState state) {
    Instant end = enrollment != null && enrollment.getExpiresAt() != null ? enrollment.getExpiresAt() : course.getEndAt();
    if (end == null || state == AccessState.ENDED || state == AccessState.NOT_ENROLLED) {
      return null;
    }
    long days = Duration.between(Instant.now(), end).toDays();
    return Math.max(days, 0);
  }

  static SubjectResponse subjectResponse(Subject subject, boolean locked, List<com.fairyland.academic.dto.AcademicDtos.MaterialResponse> files) {
    return new SubjectResponse(
        subject.getId(),
        subject.getCourseId(),
        subject.getTitle(),
        subject.getDescription(),
        subject.getSortOrder(),
        locked,
        files);
  }

  private static String relation(AuthenticatedUser user, AccessState state) {
    if (user.role().isAdmin()) {
      return "MANAGING";
    }
    if (user.role() == Role.TEACHER && state == AccessState.ACTIVE) {
      return "TEACHING";
    }
    if (state.enrolled()) {
      return "ENROLLED";
    }
    return "CATALOG";
  }

  private String enrollmentStatus(Course course, Enrollment enrollment, AccessState state) {
    if (course.isFree()) {
      return state == AccessState.ENDED ? "EXPIRED" : "ACTIVE";
    }
    if (enrollment == null) {
      return "NOT_ENROLLED";
    }
    if (enrollment.getStatus() != null && !enrollment.getStatus().isBlank()) {
      if ("ACTIVE".equalsIgnoreCase(enrollment.getStatus()) && state == AccessState.ENDED) {
        return "EXPIRED";
      }
      return enrollment.getStatus();
    }
    return state == AccessState.ENDED ? "EXPIRED" : "ACTIVE";
  }

  private String teacherName(Course course) {
    if (course.getTeacherDisplayName() != null && !course.getTeacherDisplayName().isBlank()) {
      return course.getTeacherDisplayName();
    }
    return teachers.findByCourseId(course.getId()).stream()
        .findFirst()
        .map(row -> {
          try {
            return identity.user(row.getTeacherId()).fullName();
          } catch (RuntimeException ex) {
            return "Faculty";
          }
        })
        .orElse("Faculty");
  }

  private EnrollmentView toEnrollmentView(AuthenticatedUser user, Enrollment enrollment, Course course) {
    AccessState state = access.stateFor(user, course);
    Instant expiry = enrollment.getExpiresAt();
    Long remaining = expiry == null ? null : Math.max(Duration.between(Instant.now(), expiry).toDays(), 0);
    String status = enrollmentStatus(course, enrollment, state);
    boolean active = "ACTIVE".equalsIgnoreCase(status) && state != AccessState.ENDED;
    return new EnrollmentView(
        enrollment.getId(),
        course.getId(),
        course.getTitle(),
        status,
        enrollment.getEnrolledAt(),
        enrollment.getActivatedAt(),
        expiry,
        remaining,
        enrollment.getPaymentId(),
        course.getBannerUrl(),
        course.getLectureCount(),
        teacherName(course),
        "EXPIRED".equalsIgnoreCase(status) || state == AccessState.ENDED,
        active);
  }

  private void audit(UUID enrollmentId, UUID actorId, String action, String remarks) {
    EnrollmentAudit row = new EnrollmentAudit();
    row.setEnrollmentId(enrollmentId);
    row.setActorId(actorId);
    row.setAction(action);
    row.setRemarks(remarks);
    enrollmentAudits.save(row);
  }

  private static List<String> learningPoints(Course course) {
    if (course.getObjectives() != null && !course.getObjectives().isBlank()) {
      return java.util.Arrays.stream(course.getObjectives().split("\\r?\\n"))
          .map(String::trim)
          .filter(item -> !item.isBlank())
          .toList();
    }
    List<String> points = new ArrayList<>();
    points.add("Recorded lectures you can replay any time during validity");
    if (course.getLiveClassesPerWeek() != null && course.getLiveClassesPerWeek() > 0) {
      points.add(course.getLiveClassesPerWeek() + " live classes every week");
    }
    if (course.isStudyMaterialsIncluded()) {
      points.add("Downloadable notes and study materials");
    }
    if (course.isAssignmentsIncluded()) {
      points.add("Assignments and tests with progress tracking");
    }
    return points;
  }

  private static String scheduleLabel(Course course) {
    if (course.getLiveClassesPerWeek() != null && course.getLiveClassesPerWeek() > 0) {
      return course.getLiveClassesPerWeek() + " live classes / week · Recorded lectures included";
    }
    return "Recorded lectures · Self-paced during course validity";
  }

  private static String clean(String value) {
    if (value == null || value.isBlank()) {
      return "";
    }
    return value.trim();
  }

  public List<UUID> recipientIds(UUID courseId) {
    Course course = courses.findById(courseId).orElse(null);
    Instant now = Instant.now();
    ArrayList<UUID> ids = new ArrayList<>();
    enrollments.findByCourseId(courseId).forEach(row -> {
      if (course == null || access.enrollmentActive(course, row, now) || (course.isFree() && course.isPublished())) {
        ids.add(row.getStudentId());
      }
    });
    teachers.findByCourseId(courseId).forEach(row -> ids.add(row.getTeacherId()));
    return ids.stream().distinct().toList();
  }
}
