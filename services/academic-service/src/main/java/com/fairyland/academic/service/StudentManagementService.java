package com.fairyland.academic.service;

import com.fairyland.academic.domain.StaffAttendance;
import com.fairyland.academic.domain.StudentEnrollment;
import com.fairyland.academic.domain.StudentFeeAccount;
import com.fairyland.academic.domain.StudentGuardian;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.dto.StudentManagementDtos.FilterOptions;
import com.fairyland.academic.dto.StudentManagementDtos.PageResult;
import com.fairyland.academic.dto.StudentManagementDtos.StudentRow;
import com.fairyland.academic.dto.StudentManagementDtos.Summary;
import com.fairyland.academic.repo.StaffAttendanceRepository;
import com.fairyland.academic.repo.StudentEnrollmentRepository;
import com.fairyland.academic.repo.StudentFeeAccountRepository;
import com.fairyland.academic.repo.StudentGuardianRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.Role;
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

  @Autowired
  public StudentManagementService(
      EntityManager entityManager,
      StudentRecordRepository students,
      StudentEnrollmentRepository enrollments,
      StudentFeeAccountRepository feeAccounts,
      StudentGuardianRepository guardians,
      StaffAttendanceRepository attendance) {
    this.entityManager = entityManager;
    this.students = students;
    this.enrollments = enrollments;
    this.feeAccounts = feeAccounts;
    this.guardians = guardians;
    this.attendance = attendance;
  }

  public Summary summary(AuthenticatedUser user) {
    requireStaff(user);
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
        List.of("ACTIVE", "INACTIVE", "COMPLETED", "DROPPED"));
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

    long total = countSearch(trimmed, session, cls, sec, fee, enroll);
    List<UUID> ids = searchIds(trimmed, session, cls, sec, fee, enroll, safePage, safeSize);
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

  private long countSearch(
      String q, String session, String cls, String sec, String fee, String enroll) {
    Query query = entityManager.createNativeQuery(buildCountSql(q, session, cls, sec, fee, enroll));
    bindSearch(query, q, session, cls, sec, fee, enroll);
    return ((Number) query.getSingleResult()).longValue();
  }

  @SuppressWarnings("unchecked")
  private List<UUID> searchIds(
      String q, String session, String cls, String sec, String fee, String enroll, int page, int size) {
    Query query = entityManager.createNativeQuery(buildSearchSql(q, session, cls, sec, fee, enroll));
    bindSearch(query, q, session, cls, sec, fee, enroll);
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

  private void bindSearch(Query query, String q, String session, String cls, String sec, String fee, String enroll) {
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
  }

  private String buildFilterClause(String q, String session, String cls, String sec, String fee, String enroll) {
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
    return sql.toString();
  }

  private String buildCountSql(String q, String session, String cls, String sec, String fee, String enroll) {
    return """
        SELECT COUNT(DISTINCT s.id)
        FROM students s
        INNER JOIN student_enrollments e ON e.student_id = s.id
        LEFT JOIN student_guardians g ON g.student_id = s.id
        LEFT JOIN student_fee_accounts f ON f.student_id = s.id
        """
        + buildFilterClause(q, session, cls, sec, fee, enroll);
  }

  private String buildSearchSql(String q, String session, String cls, String sec, String fee, String enroll) {
    return """
        SELECT s.id
        FROM students s
        INNER JOIN student_enrollments e ON e.student_id = s.id
        LEFT JOIN student_guardians g ON g.student_id = s.id
        LEFT JOIN student_fee_accounts f ON f.student_id = s.id
        """
        + buildFilterClause(q, session, cls, sec, fee, enroll)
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
