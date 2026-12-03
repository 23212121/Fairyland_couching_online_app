package com.fairyland.academic.service;

import com.fairyland.academic.domain.StaffAttendance;
import com.fairyland.academic.domain.StudentEnrollment;
import com.fairyland.academic.domain.StudentFeeAccount;
import com.fairyland.academic.domain.StudentGuardian;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.dto.SchoolOpsDtos.AttendanceLine;
import com.fairyland.academic.dto.SchoolOpsDtos.FeeLine;
import com.fairyland.academic.dto.SchoolOpsDtos.PerformanceLine;
import com.fairyland.academic.dto.SchoolOpsDtos.StudentProfile;
import com.fairyland.academic.dto.SchoolOpsDtos.StudentStatusRequest;
import com.fairyland.academic.dto.StudentManagementDtos.FilterOptions;
import com.fairyland.academic.dto.StudentManagementDtos.PageResult;
import com.fairyland.academic.dto.StudentManagementDtos.StudentRow;
import com.fairyland.academic.dto.StudentManagementDtos.Summary;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.StaffAttendanceRepository;
import com.fairyland.academic.repo.StaffPerformanceRepository;
import com.fairyland.academic.repo.StudentEnrollmentRepository;
import com.fairyland.academic.repo.StudentFeeAccountRepository;
import com.fairyland.academic.repo.StudentFeeRepository;
import com.fairyland.academic.repo.StudentGuardianRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import java.util.Set;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.Role;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import jakarta.persistence.EntityManager;
import jakarta.persistence.Query;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class StudentManagementService {
  private static final int MAX_PAGE_SIZE = 100;

  private final EntityManager entityManager;
  private final StudentRecordRepository students;
  private final StudentEnrollmentRepository enrollments;
  private final StudentFeeAccountRepository feeAccounts;
  private final StudentGuardianRepository guardians;
  private final StaffAttendanceRepository attendance;
  private final StaffPerformanceRepository performance;
  private final StudentFeeRepository feeLines;
  private final SectionEnrollmentRepository sectionEnrollments;
  private final SchoolGradeSectionRepository gradeSections;
  private final SchoolGradeClassRepository gradeClasses;
  private final ClassCatalogService classCatalog;

  @Autowired
  public StudentManagementService(
      EntityManager entityManager,
      StudentRecordRepository students,
      StudentEnrollmentRepository enrollments,
      StudentFeeAccountRepository feeAccounts,
      StudentGuardianRepository guardians,
      StaffAttendanceRepository attendance,
      StaffPerformanceRepository performance,
      StudentFeeRepository feeLines,
      SectionEnrollmentRepository sectionEnrollments,
      SchoolGradeSectionRepository gradeSections,
      SchoolGradeClassRepository gradeClasses,
      ClassCatalogService classCatalog) {
    this.entityManager = entityManager;
    this.students = students;
    this.enrollments = enrollments;
    this.feeAccounts = feeAccounts;
    this.guardians = guardians;
    this.attendance = attendance;
    this.performance = performance;
    this.feeLines = feeLines;
    this.sectionEnrollments = sectionEnrollments;
    this.gradeSections = gradeSections;
    this.gradeClasses = gradeClasses;
    this.classCatalog = classCatalog;
  }

  public Summary summary(AuthenticatedUser user) {
    requireStaff(user);
    Set<UUID> allowedUserIds = allowedStudentUserIds(user);
    if (allowedUserIds != null) {
      long total = allowedUserIds.size();
      return new Summary(total, total, BigDecimal.ZERO, 0, 0, 0);
    }
    long total = students.count();
    long active = countActiveEnrollments();
    BigDecimal pending = sumOutstanding();
    int collectedPct = feeCollectionPercent();
    long pendingAdmission = countPendingAdmission();
    long feeDueStudents = countFeeDueStudents();
    return new Summary(total, active, pending, collectedPct, pendingAdmission, feeDueStudents);
  }

  public FilterOptions filterOptions(AuthenticatedUser user) {
    requireStaff(user);
    @SuppressWarnings("unchecked")
    List<String> sessions = entityManager.createQuery(
            "select distinct e.academicSession from StudentEnrollment e order by e.academicSession desc", String.class)
        .getResultList();
    @SuppressWarnings("unchecked")
    List<String> classes = entityManager.createQuery(
            "select distinct e.className from StudentEnrollment e order by e.className", String.class)
        .getResultList();
    @SuppressWarnings("unchecked")
    List<String> sections = entityManager.createQuery(
            "select distinct e.batchName from StudentEnrollment e where e.batchName is not null and e.batchName <> '' order by e.batchName",
            String.class)
        .getResultList();
    return new FilterOptions(
        sessions,
        classes,
        sections,
        List.of("PAID", "PARTIAL", "PENDING", "UNPAID", "OVERDUE"),
        List.of("ACTIVE", "INACTIVE", "COMPLETED", "DROPPED", "WITHDRAWN", "ALUMNI"));
  }

  public StudentProfile profileByUser(AuthenticatedUser user, UUID userId) {
    StudentRecord s = students.findByUserId(userId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    return profile(user, s.getId());
  }

  public StudentProfile profile(AuthenticatedUser user, UUID studentId) {
    requireStaff(user);
    StudentRecord s = students.findById(studentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    Set<UUID> allowed = allowedStudentUserIds(user);
    if (allowed != null && !allowed.contains(s.getUserId())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This student is not in your assigned classes");
    }
    StudentEnrollment e = enrollments.findByStudentId(s.getId()).orElse(null);
    StudentFeeAccount f = feeAccounts.findByStudentId(s.getId()).orElse(null);
    StudentGuardian g = guardians.findByStudentId(s.getId()).orElse(null);
    int attendancePct = attendancePercents(List.of(s.getUserId())).getOrDefault(s.getUserId(), 0);
    List<AttendanceLine> attendanceLines = attendance.findByPersonIdOrderByDayDesc(s.getUserId()).stream()
        .limit(40)
        .map(row -> new AttendanceLine(row.getDay(), row.isPresent()))
        .toList();
    List<PerformanceLine> notes = performance.findByPersonIdOrderByCreatedAtDesc(s.getUserId()).stream()
        .limit(20)
        .map(row -> new PerformanceLine(row.getId(), row.getNote(), row.getCreatedAt()))
        .toList();
    List<FeeLine> fees = feeLines.findByStudentIdOrderByMonthDesc(s.getId()).stream()
        .map(row -> new FeeLine(row.getId(), row.getMonth(), row.getAmount(), row.isPaid()))
        .toList();
    String catalogClass = null;
    String catalogSection = null;
    UUID catalogEnrollmentId = null;
    SectionEnrollment active = sectionEnrollments.findByStudentUserIdAndStatus(s.getUserId(), "ACTIVE").stream()
        .findFirst()
        .orElse(null);
    if (active != null) {
      catalogEnrollmentId = active.getId();
      SchoolGradeSection section = gradeSections.findById(active.getSectionId()).orElse(null);
      if (section != null) {
        catalogSection = section.getName();
        catalogClass = gradeClasses.findById(section.getClassId()).map(c -> c.getName()).orElse(null);
      }
    }
    return new StudentProfile(
        s.getId(),
        s.getUserId(),
        s.getStudentCode(),
        s.getFullName(),
        s.getEmail(),
        s.getPhone(),
        s.getGender(),
        s.getDateOfBirth(),
        s.getAddress(),
        s.getCity(),
        s.getStateName(),
        s.getPinCode(),
        s.getAccountStatus(),
        g == null ? null : g.getFullName(),
        g == null ? null : g.getPhone(),
        g == null ? null : g.getEmail(),
        e == null ? null : e.getClassName(),
        e == null ? null : e.getBatchName(),
        e == null ? null : e.getAcademicSession(),
        e == null ? null : e.getEnrollmentStatus(),
        catalogClass,
        catalogSection,
        catalogEnrollmentId,
        f == null ? "PENDING" : f.getPaymentStatus(),
        f == null ? BigDecimal.ZERO : f.getNetFee(),
        f == null ? BigDecimal.ZERO : f.getAmountReceived(),
        f == null ? BigDecimal.ZERO : f.getOutstanding(),
        attendancePct,
        attendanceLines,
        notes,
        fees);
  }

  @Transactional
  public StudentProfile updateStatus(AuthenticatedUser user, UUID studentId, StudentStatusRequest request) {
    AccessGuard.requireAdmin(user);
    StudentRecord s = students.findById(studentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    String status = request.status().trim().toUpperCase(Locale.ROOT);
    if (!Set.of("ACTIVE", "INACTIVE", "COMPLETED", "DROPPED", "WITHDRAWN", "ALUMNI").contains(status)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Unknown student status");
    }
    enrollments.findByStudentId(s.getId()).ifPresent(enrollment -> {
      enrollment.setEnrollmentStatus(status);
      enrollments.save(enrollment);
    });
    if (Set.of("WITHDRAWN", "ALUMNI", "DROPPED", "COMPLETED").contains(status)) {
      for (SectionEnrollment row : sectionEnrollments.findByStudentUserIdAndStatus(s.getUserId(), "ACTIVE")) {
        row.setStatus(status.equals("ALUMNI") ? "ALUMNI" : "WITHDRAWN");
        sectionEnrollments.save(row);
      }
    }
    return profile(user, studentId);
  }

  @Transactional(readOnly = true)
  public PageResult search(
      AuthenticatedUser user,
      String q,
      String academicSession,
      String className,
      String section,
      String feeStatus,
      String enrollmentStatus,
      int page,
      int size) {
    requireStaff(user);
    int safeSize = Math.min(Math.max(size, 1), MAX_PAGE_SIZE);
    int safePage = Math.max(page, 0);
    String trimmed = q == null ? null : q.trim();
    if (trimmed != null && trimmed.isEmpty()) {
      trimmed = null;
    }
    String session = blankToNull(academicSession);
    String cls = blankToNull(className);
    String sec = blankToNull(section);
    String fee = blankToNull(feeStatus);
    String enroll = blankToNull(enrollmentStatus);

    Set<UUID> allowedUserIds = allowedStudentUserIds(user);
    if (allowedUserIds != null && allowedUserIds.isEmpty()) {
      return new PageResult(List.of(), 0, safePage, safeSize, 0);
    }
    long total = countSearch(trimmed, session, cls, sec, fee, enroll, allowedUserIds);
    List<UUID> ids = searchIds(trimmed, session, cls, sec, fee, enroll, allowedUserIds, safePage, safeSize);
    List<StudentRow> rows = new ArrayList<>();
    if (!ids.isEmpty()) {
      Map<UUID, StudentRecord> studentMap = new HashMap<>();
      for (StudentRecord s : students.findAllById(ids)) {
        studentMap.put(s.getId(), s);
      }
      Map<UUID, StudentEnrollment> enrollmentMap = new HashMap<>();
      for (StudentEnrollment e : enrollments.findByStudentIdIn(ids)) {
        enrollmentMap.put(e.getStudentId(), e);
      }
      Map<UUID, StudentFeeAccount> feeMap = new HashMap<>();
      for (StudentFeeAccount f : feeAccounts.findByStudentIdIn(ids)) {
        feeMap.put(f.getStudentId(), f);
      }
      Map<UUID, StudentGuardian> guardianMap = new HashMap<>();
      for (StudentGuardian g : guardians.findByStudentIdIn(ids)) {
        guardianMap.put(g.getStudentId(), g);
      }
      List<UUID> userIds = new ArrayList<>();
      for (UUID id : ids) {
        StudentRecord s = studentMap.get(id);
        if (s != null) {
          userIds.add(s.getUserId());
        }
      }
      Map<UUID, Integer> attendanceMap = attendancePercents(userIds);
      for (UUID id : ids) {
        StudentRecord s = studentMap.get(id);
        if (s == null) {
          continue;
        }
        StudentEnrollment e = enrollmentMap.get(id);
        StudentFeeAccount f = feeMap.get(id);
        StudentGuardian g = guardianMap.get(id);
        rows.add(toRow(s, e, f, g, attendanceMap.getOrDefault(s.getUserId(), 0)));
      }
    }
    int totalPages = safeSize == 0 ? 0 : (int) Math.ceil((double) total / safeSize);
    return new PageResult(rows, total, safePage, safeSize, totalPages);
  }

  private StudentRow toRow(
      StudentRecord s, StudentEnrollment e, StudentFeeAccount f, StudentGuardian g, int attendancePct) {
    BigDecimal net = f == null ? BigDecimal.ZERO : f.getNetFee();
    BigDecimal paid = f == null ? BigDecimal.ZERO : f.getAmountReceived();
    BigDecimal due = f == null ? BigDecimal.ZERO : f.getOutstanding();
    String payStatus = f == null ? "PENDING" : f.getPaymentStatus();
    return new StudentRow(
        s.getId(),
        s.getUserId(),
        s.getStudentCode(),
        s.getFullName(),
        e == null ? "—" : e.getClassName(),
        e == null || e.getBatchName() == null ? "—" : e.getBatchName(),
        g == null ? "—" : g.getFullName(),
        g == null ? "—" : g.getPhone(),
        s.getPhone(),
        s.getEmail(),
        payStatus,
        net,
        paid,
        due,
        attendancePct,
        e == null ? "—" : e.getEnrollmentStatus(),
        e == null ? "—" : e.getAcademicSession());
  }

  private Map<UUID, Integer> attendancePercents(List<UUID> userIds) {
    if (userIds.isEmpty()) {
      return Map.of();
    }
    LocalDate since = LocalDate.now().minusDays(30);
    List<StaffAttendance> rows = attendance.findByPersonIdInAndDayGreaterThanEqual(userIds, since);
    Map<UUID, int[]> tallies = new HashMap<>();
    for (StaffAttendance row : rows) {
      int[] pair = tallies.computeIfAbsent(row.getPersonId(), ignored -> new int[2]);
      pair[0]++;
      if (row.isPresent()) {
        pair[1]++;
      }
    }
    Map<UUID, Integer> result = new HashMap<>();
    for (UUID id : userIds) {
      int[] pair = tallies.get(id);
      if (pair == null || pair[0] == 0) {
        result.put(id, 0);
      } else {
        result.put(id, (int) Math.round(100.0 * pair[1] / pair[0]));
      }
    }
    return result;
  }

  private long countActiveEnrollments() {
    Query query = entityManager.createQuery(
        "select count(e) from StudentEnrollment e where upper(e.enrollmentStatus) = 'ACTIVE'");
    return (long) query.getSingleResult();
  }

  private long countPendingAdmission() {
    Query query = entityManager.createQuery(
        """
        select count(s) from StudentRecord s
        where upper(coalesce(s.accountStatus, 'ACTIVE')) <> 'ACTIVE'
           or not exists (select 1 from StudentEnrollment e where e.studentId = s.id)
        """);
    return (long) query.getSingleResult();
  }

  private long countFeeDueStudents() {
    Query query = entityManager.createQuery(
        "select count(f) from StudentFeeAccount f where f.outstanding > 0");
    return (long) query.getSingleResult();
  }

  private BigDecimal sumOutstanding() {
    Query query = entityManager.createQuery(
        "select coalesce(sum(f.outstanding), 0) from StudentFeeAccount f where f.outstanding > 0");
    return (BigDecimal) query.getSingleResult();
  }

  private int feeCollectionPercent() {
    BigDecimal received = (BigDecimal) entityManager.createQuery(
            "select coalesce(sum(f.amountReceived), 0) from StudentFeeAccount f")
        .getSingleResult();
    BigDecimal net = (BigDecimal) entityManager.createQuery(
            "select coalesce(sum(f.netFee), 0) from StudentFeeAccount f")
        .getSingleResult();
    if (net.signum() <= 0) {
      return 0;
    }
    return received.multiply(BigDecimal.valueOf(100)).divide(net, 0, RoundingMode.HALF_UP).intValue();
  }

  private Set<UUID> allowedStudentUserIds(AuthenticatedUser user) {
    return user.role().isAdmin() ? null : classCatalog.assignedStudentUserIds(user);
  }

  private long countSearch(
      String q,
      String session,
      String cls,
      String sec,
      String fee,
      String enroll,
      Set<UUID> allowedUserIds) {
    Query query = entityManager.createNativeQuery(buildCountSql(q, session, cls, sec, fee, enroll, allowedUserIds));
    bindSearch(query, q, session, cls, sec, fee, enroll, allowedUserIds);
    return ((Number) query.getSingleResult()).longValue();
  }

  @SuppressWarnings("unchecked")
  private List<UUID> searchIds(
      String q,
      String session,
      String cls,
      String sec,
      String fee,
      String enroll,
      Set<UUID> allowedUserIds,
      int page,
      int size) {
    Query query = entityManager.createNativeQuery(buildSearchSql(q, session, cls, sec, fee, enroll, allowedUserIds));
    bindSearch(query, q, session, cls, sec, fee, enroll, allowedUserIds);
    query.setParameter("limit", size);
    query.setParameter("offset", (long) page * size);
    List<Object> raw = query.getResultList();
    List<UUID> ids = new ArrayList<>();
    for (Object item : raw) {
      if (item instanceof UUID uuid) {
        ids.add(uuid);
      } else {
        ids.add(UUID.fromString(item.toString()));
      }
    }
    return ids;
  }

  private void bindSearch(
      Query query,
      String q,
      String session,
      String cls,
      String sec,
      String fee,
      String enroll,
      Set<UUID> allowedUserIds) {
    if (q != null) {
      query.setParameter("q", "%" + q.toLowerCase(Locale.ROOT) + "%");
    }
    if (session != null) {
      query.setParameter("session", session);
    }
    if (cls != null) {
      query.setParameter("className", cls);
    }
    if (sec != null) {
      query.setParameter("section", sec);
    }
    if (fee != null) {
      query.setParameter("feeStatus", fee.toUpperCase(Locale.ROOT));
    }
    if (enroll != null) {
      query.setParameter("enrollmentStatus", enroll.toUpperCase(Locale.ROOT));
    }
    if (allowedUserIds != null) {
      query.setParameter("allowedUserIds", allowedUserIds);
    }
  }

  private String buildFilterClause(
      String q, String session, String cls, String sec, String fee, String enroll, Set<UUID> allowedUserIds) {
    StringBuilder sql = new StringBuilder();
    sql.append(" WHERE 1=1");
    if (q != null) {
      sql.append(" AND (LOWER(s.full_name) LIKE :q OR LOWER(s.student_code) LIKE :q");
      sql.append(" OR LOWER(COALESCE(s.phone,'')) LIKE :q OR LOWER(COALESCE(s.email,'')) LIKE :q");
      sql.append(" OR LOWER(COALESCE(g.phone,'')) LIKE :q OR LOWER(COALESCE(g.full_name,'')) LIKE :q)");
    }
    if (session != null) {
      sql.append(" AND e.academic_session = :session");
    }
    if (cls != null) {
      sql.append(" AND e.class_name = :className");
    }
    if (sec != null) {
      sql.append(" AND e.batch_name = :section");
    }
    if (fee != null) {
      sql.append(" AND UPPER(COALESCE(f.payment_status,'PENDING')) = :feeStatus");
    }
    if (enroll != null) {
      sql.append(" AND UPPER(e.enrollment_status) = :enrollmentStatus");
    }
    if (allowedUserIds != null) {
      sql.append(" AND s.user_id IN (:allowedUserIds)");
    }
    return sql.toString();
  }

  private String buildCountSql(
      String q, String session, String cls, String sec, String fee, String enroll, Set<UUID> allowedUserIds) {
    return """
        SELECT COUNT(DISTINCT s.id)
        FROM students s
        INNER JOIN student_enrollments e ON e.student_id = s.id
        LEFT JOIN student_guardians g ON g.student_id = s.id
        LEFT JOIN student_fee_accounts f ON f.student_id = s.id
        """
        + buildFilterClause(q, session, cls, sec, fee, enroll, allowedUserIds);
  }

  private String buildSearchSql(
      String q, String session, String cls, String sec, String fee, String enroll, Set<UUID> allowedUserIds) {
    return """
        SELECT s.id
        FROM students s
        INNER JOIN student_enrollments e ON e.student_id = s.id
        LEFT JOIN student_guardians g ON g.student_id = s.id
        LEFT JOIN student_fee_accounts f ON f.student_id = s.id
        """
        + buildFilterClause(q, session, cls, sec, fee, enroll, allowedUserIds)
        + " GROUP BY s.id ORDER BY MAX(s.created_at) DESC LIMIT :limit OFFSET :offset";
  }

  private static String blankToNull(String value) {
    if (value == null || value.isBlank() || value.equalsIgnoreCase("all classes")
        || value.equalsIgnoreCase("all sections") || value.equalsIgnoreCase("all fee statuses")
        || value.equalsIgnoreCase("all")) {
      return null;
    }
    return value.trim();
  }

  private static void requireStaff(AuthenticatedUser user) {
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "School staff only");
    }
  }
}
