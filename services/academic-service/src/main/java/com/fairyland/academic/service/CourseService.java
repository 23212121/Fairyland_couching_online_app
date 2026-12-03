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
import com.fairyland.academic.domain.CoursePricingPlan;
import com.fairyland.academic.domain.CourseTeacher;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.AssignTeacherRequest;
import com.fairyland.academic.dto.AcademicDtos.CourseDetail;
import com.fairyland.academic.dto.AcademicDtos.CourseLibraryResponse;
import com.fairyland.academic.dto.AcademicDtos.CourseSummary;
import com.fairyland.academic.dto.AcademicDtos.PricingPlanRequest;
import com.fairyland.academic.dto.AcademicDtos.PricingPlanView;
import com.fairyland.academic.dto.AcademicDtos.SubjectResponse;
import com.fairyland.academic.dto.AcademicDtos.TeacherAssignmentResponse;
import com.fairyland.academic.dto.AcademicDtos.UpsertCourseRequest;
import com.fairyland.academic.dto.AcademicDtos.UpsertSubjectRequest;
import com.fairyland.academic.repo.CoursePricingPlanRepository;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.academic.repo.MaterialRepository;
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
  private final CourseTeacherRepository teachers;
  private final EnrollmentRepository enrollments;
  private final MaterialRepository materials;
  private final CoursePricingPlanRepository pricingPlans;
  private final AccessService access;
  private final IdentityClient identity;

  @Autowired
  public CourseService(
      CourseRepository courses,
      SubjectRepository subjects,
      CourseTeacherRepository teachers,
      EnrollmentRepository enrollments,
      MaterialRepository materials,
      CoursePricingPlanRepository pricingPlans,
      AccessService access,
      IdentityClient identity) {
    this.courses = courses;
    this.subjects = subjects;
    this.teachers = teachers;
    this.enrollments = enrollments;
    this.materials = materials;
    this.pricingPlans = pricingPlans;
    this.access = access;
    this.identity = identity;
  }

  public List<CourseSummary> list(AuthenticatedUser user) {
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
        cards.stream().filter(item -> "EXPIRED".equals(item.libraryGroup())).toList());
  }

  public List<CourseSummary> mine(AuthenticatedUser user) {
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
    if (request.assignedTeacherId() != null) {
      assign(user, course.getId(), new AssignTeacherRequest(request.assignedTeacherId(), null));
    }
    return detail(user, course);
  }

  @Transactional
  public CourseDetail update(AuthenticatedUser user, UUID id, UpsertCourseRequest request) {
    AccessGuard.requireAdmin(user);
    Course course = access.requireCourse(id);
    apply(course, request);
    Course saved = courses.save(course);
    replacePlans(saved, request);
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
    Subject subject = new Subject();
    subject.setCourseId(courseId);
    subject.setTitle(request.title().trim());
    subject.setDescription(clean(request.description()));
    subject.setSortOrder(subjects.findByCourseIdOrderBySortOrderAsc(courseId).size());
    subjects.save(subject);
    return subjectResponse(subject, false, List.of());
  }

  @Transactional
  public SubjectResponse updateSubject(AuthenticatedUser user, UUID subjectId, UpsertSubjectRequest request) {
    Subject subject = requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    subject.setTitle(request.title().trim());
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

  private CourseSummary summary(AuthenticatedUser user, Course course) {
    AccessState state = access.stateFor(user, course);
    Enrollment enrollment = user.role() == Role.STUDENT
        ? enrollments.findByCourseIdAndStudentId(course.getId(), user.id()).orElse(null)
        : null;
    Long daysLeft = daysLeft(course, enrollment, state);
    return new CourseSummary(
        course.getId(),
        course.getTitle(),
        course.getDescription(),
        course.getPriceInr(),
        course.getStartAt(),
        course.getEndAt(),
        course.isPublished(),
        state.name(),
        state.enrolled() || (course.isFree() && state == AccessState.ACTIVE),
        relation(user, state),
        course.isFree(),
        course.isLifetime(),
        course.getValidityDays(),
        daysLeft,
        course.getClassName(),
        libraryGroup(user, course, state),
        plansOf(course.getId()));
  }

  private CourseDetail detail(AuthenticatedUser user, Course course) {
    CourseSummary card = summary(user, course);
    boolean studentLocked = user.role() == Role.STUDENT && !card.enrolled() && !course.isFree();
    boolean hideFolders = user.role() == Role.STUDENT && !card.enrolled() && !course.isPublished() && !course.isFree();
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
        card.libraryGroup(),
        card.plans());
  }

  private static String libraryGroup(AuthenticatedUser user, Course course, AccessState state) {
    if (user.role() != Role.STUDENT) {
      return "CATALOG";
    }
    if (course.isFree()) {
      return "FREE";
    }
    if (state == AccessState.ACTIVE || state == AccessState.NOT_STARTED) {
      return "PURCHASED";
    }
    if (state == AccessState.ENDED) {
      return "EXPIRED";
    }
    return "EXPLORE";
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
