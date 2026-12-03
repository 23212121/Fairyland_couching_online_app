package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.MenuRight;
import com.fairyland.academic.domain.StaffAttendance;
import com.fairyland.academic.domain.StaffPerformance;
import com.fairyland.academic.domain.StaffSalary;
import com.fairyland.academic.domain.StudentAdmission;
import com.fairyland.academic.domain.StudentClassRecord;
import com.fairyland.academic.domain.StudentFee;
import com.fairyland.academic.domain.TeacherOnboarding;
import com.fairyland.academic.domain.TeacherSubject;
import com.fairyland.academic.dto.SchoolDtos.AdmissionRequest;
import com.fairyland.academic.dto.SchoolDtos.AdmissionView;
import com.fairyland.academic.dto.SchoolDtos.AttendanceRequest;
import com.fairyland.academic.dto.SchoolDtos.AttendanceView;
import com.fairyland.academic.dto.SchoolDtos.ClassRequest;
import com.fairyland.academic.dto.SchoolDtos.ClassView;
import com.fairyland.academic.dto.SchoolDtos.FeeView;
import com.fairyland.academic.dto.SchoolDtos.MoneyRequest;
import com.fairyland.academic.dto.SchoolDtos.OnboardRequest;
import com.fairyland.academic.dto.SchoolDtos.OnboardView;
import com.fairyland.academic.dto.SchoolDtos.PerformanceRequest;
import com.fairyland.academic.dto.SchoolDtos.PerformanceView;
import com.fairyland.academic.dto.SchoolDtos.PeriodRequest;
import com.fairyland.academic.dto.SchoolDtos.RightRequest;
import com.fairyland.academic.dto.SchoolDtos.RightView;
import com.fairyland.academic.dto.SchoolDtos.PeriodView;
import com.fairyland.academic.dto.SchoolDtos.SalaryView;
import com.fairyland.academic.dto.SchoolDtos.StudentClassAssignmentView;
import com.fairyland.academic.dto.SchoolDtos.SubjectRequest;
import com.fairyland.academic.dto.SchoolDtos.SubjectView;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.MenuRightRepository;
import com.fairyland.academic.repo.StaffAttendanceRepository;
import com.fairyland.academic.repo.StaffPerformanceRepository;
import com.fairyland.academic.repo.StaffSalaryRepository;
import com.fairyland.academic.repo.StudentAdmissionRepository;
import com.fairyland.academic.repo.StudentClassRepository;
import com.fairyland.academic.repo.StudentFeeRepository;
import com.fairyland.academic.repo.TeacherOnboardingRepository;
import com.fairyland.academic.repo.TeacherSubjectRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.ids.PublicIdGenerator;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.academic.dto.SchoolDtos.LinkTeacherUserRequest;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.math.BigDecimal;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SchoolService {
  private static final Pattern MONTH = Pattern.compile("\\d{4}-\\d{2}");
  private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm");

  private final TeacherSubjectRepository subjects;
  private final ClassPeriodRepository periods;
  private final StaffAttendanceRepository attendance;
  private final StaffPerformanceRepository performance;
  private final StaffSalaryRepository salaries;
  private final StudentClassRepository classes;
  private final StudentFeeRepository fees;
  private final TeacherOnboardingRepository onboarding;
  private final StudentAdmissionRepository admissions;
  private final MenuRightRepository rights;
  private final IdentityClient identity;

  @PersistenceContext
  private EntityManager entityManager;

  private static final List<MenuSeed> MENUS = List.of(
      new MenuSeed("upload", "Upload", 10),
      new MenuSeed("watch_videos", "Watch videos", 11),
      new MenuSeed("upload_video", "Upload video", 12),
      new MenuSeed("study_menus", "Study menus", 20),
      new MenuSeed("syllabus", "Syllabus", 25),
      new MenuSeed("downloads", "Downloads", 30),
      new MenuSeed("saved", "Saved Items", 40),
      new MenuSeed("plus", "Plus", 50),
      new MenuSeed("bookshala", "Pass Bookshala", 60),
      new MenuSeed("quiz", "Khelo Quiz", 70),
      new MenuSeed("create_test", "Create Test", 80),
      new MenuSeed("give_test", "Give test", 90),
      new MenuSeed("ask_doubt", "Ask Doubt", 100),
      new MenuSeed("wishlist", "Wishlist", 110),
      new MenuSeed("omr", "Digital OMR", 120),
      new MenuSeed("helpdesk", "Helpdesk", 130),
      new MenuSeed("scan", "Scan QR code", 140),
      new MenuSeed("settings", "Settings", 150),
      new MenuSeed("hrm", "HRM", 155),
      new MenuSeed("hrm_manage", "HRM manage", 156),
      new MenuSeed("leave_admin_override", "LEAVE_ADMIN_OVERRIDE", 157),
      new MenuSeed("school_manage", "School manage", 160),
      new MenuSeed("school_dashboard", "School manage dashboard", 161),
      new MenuSeed("school_attendance", "School attendance", 162),
      new MenuSeed("school_exams", "School exams", 163),
      new MenuSeed("school_finance", "School finance", 164),
      new MenuSeed("school_reports", "School reports", 165),
      new MenuSeed("teacher", "Teacher", 170),
      new MenuSeed("teacher_onboard", "Teacher onboard", 180),
      new MenuSeed("student", "Student", 190),
      new MenuSeed("student_admission", "Student admission", 200),
      new MenuSeed("student_board", "Student board", 205),
      new MenuSeed("menu_rights", "Rights", 210));

  @Autowired
  public SchoolService(
      TeacherSubjectRepository subjects,
      ClassPeriodRepository periods,
      StaffAttendanceRepository attendance,
      StaffPerformanceRepository performance,
      StaffSalaryRepository salaries,
      StudentClassRepository classes,
      StudentFeeRepository fees,
      TeacherOnboardingRepository onboarding,
      StudentAdmissionRepository admissions,
      MenuRightRepository rights,
      IdentityClient identity) {
    this.subjects = subjects;
    this.periods = periods;
    this.attendance = attendance;
    this.performance = performance;
    this.salaries = salaries;
    this.classes = classes;
    this.fees = fees;
    this.onboarding = onboarding;
    this.admissions = admissions;
    this.rights = rights;
    this.identity = identity;
  }

  public List<SubjectView> subjects(AuthenticatedUser user, UUID teacherId) {
    requireSelfOrAdmin(user, teacherId);
    return subjects.findByTeacherIdOrderBySubjectNameAsc(teacherId).stream().map(this::subjectView).toList();
  }

  @Transactional
  public SubjectView addSubject(AuthenticatedUser user, UUID teacherId, SubjectRequest body) {
    AccessGuard.requireAdmin(user);
    TeacherSubject row = new TeacherSubject();
    row.setTeacherId(teacherId);
    row.setSubjectName(cleanName(body.subjectName()));
    row.setClassName(cleanName(body.className()));
    return subjectView(subjects.save(row));
  }

  @Transactional
  public void deleteSubject(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    if (!subjects.existsById(id)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Subject not found");
    }
    subjects.deleteById(id);
  }

  public List<PeriodView> periods(AuthenticatedUser user, UUID teacherId) {
    requireSelfOrAdmin(user, teacherId);
    Map<UUID, String> names = teacherNames();
    return periods.findByTeacherIdOrderByStartTimeAsc(teacherId).stream().map(row -> periodView(row, names)).toList();
  }

  public List<PeriodView> allPeriods(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    Map<UUID, String> names = teacherNames();
    List<ClassPeriod> rows = user.role().isAdmin()
        ? periods.findAll()
        : periods.findByTeacherIdOrderByStartTimeAsc(user.id());
    return rows.stream()
        .sorted(Comparator.comparing(ClassPeriod::getStartTime).thenComparing(ClassPeriod::getClassName))
        .map(row -> periodView(row, names))
        .toList();
  }

  @Transactional
  public PeriodView addPeriod(AuthenticatedUser user, UUID teacherId, PeriodRequest body) {
    AccessGuard.requireAdmin(user);
    requireTeacher(teacherId);
    String start = clock(body.startTime());
    String end = clock(body.endTime());
    if (!LocalTime.parse(end, CLOCK).isAfter(LocalTime.parse(start, CLOCK))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End time must be after the start time");
    }
    String days = ScheduleConflictSupport.normalizeDays(body.days());
    Optional<ClassPeriod> overlap =
        ScheduleConflictSupport.overlapping(periods.findByTeacherIdOrderByStartTimeAsc(teacherId), start, end, days, null);
    if (overlap.isPresent()) {
      ClassPeriod existing = overlap.get();
      throw new ApiException(
          HttpStatus.CONFLICT,
          "Scheduling conflict: "
              + existing.getClassName()
              + " "
              + existing.getSubjectName()
              + " "
              + existing.getStartTime()
              + "–"
              + existing.getEndTime()
              + ". Reschedule the existing class, pick another time, or choose another teacher.");
    }
    ClassPeriod row = new ClassPeriod();
    row.setTeacherId(teacherId);
    row.setSubjectName(cleanName(body.subjectName()));
    row.setClassName(cleanName(body.className()));
    row.setSectionName(body.sectionName() == null || body.sectionName().isBlank() ? null : cleanName(body.sectionName()));
    row.setStartTime(start);
    row.setEndTime(end);
    row.setDays(days);
    row.setRoom(body.room() == null || body.room().isBlank() ? null : body.room().trim());
    row.setStatus("ACTIVE");
    return periodView(periods.save(row), teacherNames());
  }

  @Transactional
  public void deletePeriod(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    if (!periods.existsById(id)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Class time not found");
    }
    periods.deleteById(id);
  }

  public List<AttendanceView> attendance(AuthenticatedUser user, UUID personId) {
    requireSelfOrAdmin(user, personId);
    return attendance.findByPersonIdOrderByDayDesc(personId).stream().map(this::attendanceView).toList();
  }

  @Transactional
  public AttendanceView markAttendance(AuthenticatedUser user, UUID personId, AttendanceRequest body) {
    AccessGuard.requireAdmin(user);
    StaffAttendance row = attendance.findByPersonIdAndDay(personId, body.day()).orElseGet(StaffAttendance::new);
    row.setPersonId(personId);
    row.setDay(body.day());
    row.setPresent(body.present());
    return attendanceView(attendance.save(row));
  }

  public List<PerformanceView> performance(AuthenticatedUser user, UUID personId) {
    requireSelfOrAdmin(user, personId);
    return performance.findByPersonIdOrderByCreatedAtDesc(personId).stream().map(this::performanceView).toList();
  }

  @Transactional
  public PerformanceView addPerformance(AuthenticatedUser user, UUID personId, PerformanceRequest body) {
    AccessGuard.requireAdmin(user);
    StaffPerformance row = new StaffPerformance();
    row.setPersonId(personId);
    row.setNote(body.note().trim());
    row.setRating(body.rating());
    return performanceView(performance.save(row));
  }

  public List<SalaryView> salary(AuthenticatedUser user, UUID personId) {
    AccessGuard.requireAdmin(user);
    return salaries.findByPersonIdOrderByMonthDesc(personId).stream().map(this::salaryView).toList();
  }

  @Transactional
  public SalaryView saveSalary(AuthenticatedUser user, UUID personId, MoneyRequest body) {
    AccessGuard.requireAdmin(user);
    String month = month(body.month());
    StaffSalary row = salaries.findByPersonIdAndMonth(personId, month).orElseGet(StaffSalary::new);
    row.setPersonId(personId);
    row.setMonth(month);
    row.setAmount(money(body.amount()));
    row.setPaid(body.paid());
    return salaryView(salaries.save(row));
  }

  public List<StudentClassAssignmentView> listStudentClasses(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    Map<UUID, String> names = studentNames();
    return classes.findAll().stream()
        .sorted(Comparator.comparing(StudentClassRecord::getClassName).thenComparing(StudentClassRecord::getStudentId))
        .map(row -> new StudentClassAssignmentView(
            row.getId(),
            row.getStudentId(),
            names.getOrDefault(row.getStudentId(), "Student"),
            row.getClassName()))
        .toList();
  }

  public ClassView studentClass(AuthenticatedUser user, UUID studentId) {
    AccessGuard.requireTeacherOrAdmin(user);
    return classes.findByStudentId(studentId).map(this::classView).orElse(null);
  }

  @Transactional
  public ClassView saveStudentClass(AuthenticatedUser user, UUID studentId, ClassRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    StudentClassRecord row = classes.findByStudentId(studentId).orElseGet(StudentClassRecord::new);
    row.setStudentId(studentId);
    row.setClassName(cleanName(body.className()));
    return classView(classes.save(row));
  }

  public List<FeeView> fees(AuthenticatedUser user, UUID studentId) {
    AccessGuard.requireAdmin(user);
    return fees.findByStudentIdOrderByMonthDesc(studentId).stream().map(this::feeView).toList();
  }

  @Transactional
  public FeeView saveFee(AuthenticatedUser user, UUID studentId, MoneyRequest body) {
    AccessGuard.requireAdmin(user);
    String month = month(body.month());
    StudentFee row = fees.findByStudentIdAndMonth(studentId, month).orElseGet(StudentFee::new);
    row.setStudentId(studentId);
    row.setMonth(month);
    row.setAmount(money(body.amount()));
    row.setPaid(body.paid());
    return feeView(fees.save(row));
  }

  private String text(String value, int max) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty() || cleaned.length() > max) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use " + max + " characters or fewer");
    }
    return cleaned;
  }

  private String cleanName(String value) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty() || cleaned.length() > 120) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a name of 120 characters or fewer");
    }
    return cleaned;
  }

  private String clock(String value) {
    try {
      return ScheduleConflictSupport.clock(value);
    } catch (RuntimeException ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a time like 08:00");
    }
  }

  private String month(String value) {
    String cleaned = value == null ? "" : value.trim();
    if (!MONTH.matcher(cleaned).matches()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a month like 2026-10");
    }
    int monthNumber = Integer.parseInt(cleaned.substring(5));
    if (monthNumber < 1 || monthNumber > 12) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a month like 2026-10");
    }
    return cleaned;
  }

  private BigDecimal money(BigDecimal amount) {
    if (amount == null || amount.signum() < 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter an amount of zero or more");
    }
    return amount;
  }

  private SubjectView subjectView(TeacherSubject row) {
    return new SubjectView(row.getId(), row.getTeacherId(), row.getSubjectName(), row.getClassName());
  }

  private Map<UUID, String> teacherNames() {
    return identity.byRole(Role.TEACHER).stream()
        .collect(Collectors.toMap(UserInfo::id, user -> user.fullName() == null || user.fullName().isBlank() ? user.email() : user.fullName(), (a, b) -> a));
  }

  private Map<UUID, String> studentNames() {
    return identity.byRole(Role.STUDENT).stream()
        .collect(Collectors.toMap(UserInfo::id, user -> user.fullName() == null || user.fullName().isBlank() ? user.email() : user.fullName(), (a, b) -> a));
  }

  private void requireTeacher(UUID teacherId) {
    boolean ok =
        identity.byRole(Role.TEACHER).stream().anyMatch(user -> user.id().equals(teacherId));
    if (!ok) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid teacher account");
    }
  }

  private PeriodView periodView(ClassPeriod row, Map<UUID, String> names) {
    String teacherName = names.getOrDefault(row.getTeacherId(), "Teacher");
    String start = row.getStartTime();
    String end = row.getEndTime();
    int duration = 0;
    try {
      duration = ScheduleConflictSupport.durationMinutes(start, end);
    } catch (Exception ignored) {
      duration = 0;
    }
    return new PeriodView(
        row.getId(),
        row.getTeacherId(),
        teacherName,
        row.getSubjectName(),
        row.getClassName(),
        row.getSectionName(),
        start,
        end,
        row.getDays() == null || row.getDays().isBlank() ? ScheduleConflictSupport.DEFAULT_DAYS : row.getDays(),
        row.getRoom(),
        row.getStatus() == null || row.getStatus().isBlank() ? "ACTIVE" : row.getStatus(),
        duration);
  }

  private AttendanceView attendanceView(StaffAttendance row) {
    return new AttendanceView(row.getId(), row.getPersonId(), row.getDay(), row.isPresent());
  }

  private PerformanceView performanceView(StaffPerformance row) {
    return new PerformanceView(row.getId(), row.getPersonId(), row.getNote(), row.getRating(), row.getCreatedAt());
  }

  private SalaryView salaryView(StaffSalary row) {
    return new SalaryView(row.getId(), row.getPersonId(), row.getMonth(), row.getAmount(), row.isPaid());
  }

  private ClassView classView(StudentClassRecord row) {
    return new ClassView(row.getId(), row.getStudentId(), row.getClassName());
  }

  private FeeView feeView(StudentFee row) {
    return new FeeView(row.getId(), row.getStudentId(), row.getMonth(), row.getAmount(), row.isPaid());
  }

  public List<OnboardView> onboarding(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return onboarding.findAllByOrderByJoiningDateDesc().stream().map(this::onboardView).toList();
  }

  @Transactional
  public OnboardView addOnboarding(AuthenticatedUser user, OnboardRequest body) {
    AccessGuard.requireAdmin(user);
    TeacherOnboarding row = new TeacherOnboarding();
    row.setTeacherCode(nextTeacherCode());
    applyOnboarding(row, body);
    return onboardView(onboarding.save(row));
  }

  private void applyOnboarding(TeacherOnboarding row, OnboardRequest body) {
    String contract = contract(body.contractType());
    if (body.endDate() != null && body.endDate().isBefore(body.joiningDate())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End date must be on or after the joining date");
    }
    row.setFullName(text(body.fullName(), 160));
    row.setPhone(phone(body.phone()));
    row.setQualification(text(body.qualification(), 160));
    row.setHighestQualification(text(body.highestQualification(), 160));
    row.setJoiningDate(body.joiningDate());
    row.setEndDate(body.endDate());
    row.setContractType(contract);
  }

  @Transactional
  public OnboardView updateOnboarding(AuthenticatedUser user, UUID id, OnboardRequest body) {
    AccessGuard.requireAdmin(user);
    TeacherOnboarding row = onboarding.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Teacher not found"));
    applyOnboarding(row, body);
    return onboardView(onboarding.save(row));
  }

  @Transactional
  public OnboardView linkTeacherUser(AuthenticatedUser user, UUID id, LinkTeacherUserRequest body) {
    AccessGuard.requireAdmin(user);
    TeacherOnboarding row = onboarding.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Teacher not found"));
    UserInfo account = identity.user(body.userId());
    if (account.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Link a teacher-role account only");
    }
    row.setUserId(body.userId());
    onboarding.save(row);
    if (row.getTeacherCode() != null && !row.getTeacherCode().isBlank()) {
      identity.assignPublicId(body.userId(), row.getTeacherCode());
    }
    return onboardView(row);
  }

  public List<AdmissionView> admissions(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return admissions.findAllByOrderByAdmissionDateDesc().stream().map(this::admissionView).toList();
  }

  @Transactional
  public AdmissionView addAdmission(AuthenticatedUser user, AdmissionRequest body) {
    AccessGuard.requireAdmin(user);
    StudentAdmission row = new StudentAdmission();
    row.setAdmissionCode(nextAdmissionCode());
    row.setFullName(text(body.fullName(), 160));
    row.setPhone(phone(body.phone()));
    row.setClassName(cleanName(body.className()));
    row.setAdmissionDate(body.admissionDate());
    row.setParentName(text(body.parentName(), 160));
    row.setParentPhone(phone(body.parentPhone()));
    return admissionView(admissions.save(row));
  }

  @Transactional
  public List<RightView> rights(AuthenticatedUser user) {
    for (MenuSeed seed : MENUS) {
      if (rights.findByMenuKey(seed.key()).isEmpty()) {
        MenuRight row = new MenuRight();
        row.setMenuKey(seed.key());
        row.setMenuName(seed.name());
        row.setAssigned(1);
        row.setSortOrder(seed.order());
        rights.save(row);
      }
    }
    return rights.findAllByOrderBySortOrderAsc().stream().map(this::rightView).toList();
  }

  @Transactional
  public RightView assignRight(AuthenticatedUser user, String menuKey, RightRequest body) {
    AccessGuard.requireAdmin(user);
    int assigned = body.assigned();
    if ("menu_rights".equals(menuKey) && assigned == 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Keep Rights on so an administrator can assign the other menus");
    }
    MenuRight row = rights.findByMenuKey(menuKey).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Menu not found"));
    row.setAssigned(assigned);
    return rightView(rights.save(row));
  }

  private String phone(String value) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.length() < 8 || cleaned.length() > 30) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number");
    }
    return cleaned;
  }

  private String contract(String value) {
    String cleaned = value == null ? "" : value.trim().toUpperCase();
    if (!cleaned.equals("CONTRACT") && !cleaned.equals("PERMANENT")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose contract or permanent");
    }
    return cleaned;
  }

  private OnboardView onboardView(TeacherOnboarding row) {
    if (row.getTeacherCode() == null || row.getTeacherCode().isBlank()) {
      row.setTeacherCode(nextTeacherCode());
      onboarding.save(row);
    }
    String loginEmail = null;
    if (row.getUserId() != null) {
      try {
        loginEmail = identity.user(row.getUserId()).email();
      } catch (ApiException ignored) {
        loginEmail = null;
      }
    }
    return new OnboardView(
        row.getId(),
        row.getTeacherCode(),
        row.getFullName(),
        row.getPhone(),
        row.getQualification(),
        row.getHighestQualification(),
        row.getJoiningDate(),
        row.getEndDate(),
        row.getContractType(),
        row.getUserId(),
        loginEmail);
  }

  private AdmissionView admissionView(StudentAdmission row) {
    if (row.getAdmissionCode() == null || row.getAdmissionCode().isBlank()) {
      row.setAdmissionCode(nextAdmissionCode());
      admissions.save(row);
    }
    return new AdmissionView(
        row.getId(),
        row.getAdmissionCode(),
        row.getFullName(),
        row.getPhone(),
        row.getClassName(),
        row.getAdmissionDate(),
        row.getParentName(),
        row.getParentPhone());
  }

  private RightView rightView(MenuRight row) {
    return new RightView(row.getId(), row.getMenuKey(), row.getMenuName(), row.getAssigned());
  }

  private String nextTeacherCode() {
    return PublicIdGenerator.next(entityManager, "teacher_code_seq", "TCH-");
  }

  private String nextAdmissionCode() {
    return PublicIdGenerator.next(entityManager, "admission_code_seq", "ADM-");
  }

  private static void requireSelfOrAdmin(AuthenticatedUser user, UUID personId) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (!user.role().isAdmin() && !user.id().equals(personId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only view your own records");
    }
  }

  private record MenuSeed(String key, String name, int order) {}
}
