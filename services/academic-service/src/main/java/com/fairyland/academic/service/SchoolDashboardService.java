package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.StaffAttendance;
import com.fairyland.academic.domain.StaffPerformance;
import com.fairyland.academic.domain.StudentFee;
import com.fairyland.academic.domain.StudentFeeAccount;
import com.fairyland.academic.domain.TeacherSubject;
import com.fairyland.academic.dto.SchoolDtos.DashboardAttendance;
import com.fairyland.academic.dto.SchoolDtos.DashboardCounts;
import com.fairyland.academic.dto.SchoolDtos.DashboardExams;
import com.fairyland.academic.dto.SchoolDtos.DashboardFees;
import com.fairyland.academic.dto.SchoolDtos.DashboardSubjectBar;
import com.fairyland.academic.dto.SchoolDtos.DashboardTimetableRow;
import com.fairyland.academic.dto.SchoolDtos.DashboardSummary;
import com.fairyland.academic.dto.SchoolDtos.DashboardView;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.StaffAttendanceRepository;
import com.fairyland.academic.repo.StaffPerformanceRepository;
import com.fairyland.academic.repo.StudentAdmissionRepository;
import com.fairyland.academic.repo.StudentClassRepository;
import com.fairyland.academic.repo.StudentFeeAccountRepository;
import com.fairyland.academic.repo.StudentFeeRepository;
import com.fairyland.academic.repo.TeacherOnboardingRepository;
import com.fairyland.academic.repo.TeacherSubjectRepository;
import com.fairyland.common.Role;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;

@Service
public class SchoolDashboardService {
  private static final DateTimeFormatter DISPLAY_TIME = DateTimeFormatter.ofPattern("h:mm a");
  private static final DateTimeFormatter SLOT_KEY = DateTimeFormatter.ofPattern("HH:mm");

  private final IdentityClient identity;
  private final StudentClassRepository classes;
  private final StudentAdmissionRepository admissions;
  private final TeacherOnboardingRepository onboarding;
  private final StaffAttendanceRepository attendance;
  private final StudentFeeRepository fees;
  private final StudentFeeAccountRepository feeAccounts;
  private final StaffPerformanceRepository performance;
  private final ClassPeriodRepository periods;
  private final TeacherSubjectRepository subjects;
  private final TeacherDashboardService teacherDashboard;
  private final ClassCatalogService classCatalog;

  public SchoolDashboardService(
      IdentityClient identity,
      StudentClassRepository classes,
      StudentAdmissionRepository admissions,
      TeacherOnboardingRepository onboarding,
      StaffAttendanceRepository attendance,
      StudentFeeRepository fees,
      StudentFeeAccountRepository feeAccounts,
      StaffPerformanceRepository performance,
      ClassPeriodRepository periods,
      TeacherSubjectRepository subjects,
      TeacherDashboardService teacherDashboard,
      ClassCatalogService classCatalog) {
    this.identity = identity;
    this.classes = classes;
    this.admissions = admissions;
    this.onboarding = onboarding;
    this.attendance = attendance;
    this.fees = fees;
    this.feeAccounts = feeAccounts;
    this.performance = performance;
    this.periods = periods;
    this.subjects = subjects;
    this.teacherDashboard = teacherDashboard;
    this.classCatalog = classCatalog;
  }

  public DashboardView dashboard(AuthenticatedUser user, LocalDate date) {
    AccessGuard.requireTeacherOrAdmin(user);
    LocalDate day = date == null ? LocalDate.now() : date;
    var teacher = teacherDashboard.build(user, day);
    Set<UUID> studentIds;
    if (teacher != null) {
      studentIds = classCatalog.assignedStudentUserIds(user);
      if (studentIds == null) {
        studentIds = Set.of();
      }
    } else {
      studentIds = identity.byRole(Role.STUDENT).stream().map(UserInfo::id).collect(Collectors.toSet());
    }
    Set<UUID> teacherIds = identity.byRole(Role.TEACHER).stream().map(UserInfo::id).collect(Collectors.toSet());
    DashboardCounts countRow = teacher == null
        ? counts()
        : new DashboardCounts(teacher.totalStudents(), 1, 0, teacher.assignedClassesToday());
    DashboardAttendance students = teacher == null
        ? attendanceForGroup(day, studentIds, 82, 8, 6, 4)
        : realAttendance(day, studentIds);
    DashboardAttendance teachers = teacher == null
        ? attendanceForGroup(day, teacherIds, 85, 4, 6, 5)
        : attendanceForGroup(day, Set.of(user.id()), 100, 0, 0, 0);
    DashboardFees feeRow = teacher == null ? feeTotals() : emptyFees();
    return new DashboardView(
        countRow,
        summary(countRow, students, teachers, feeRow),
        "Fairyland School",
        academicYear(day),
        day,
        students,
        teachers,
        feeRow,
        examSummary(),
        timetable(user),
        teacher);
  }

  private DashboardAttendance realAttendance(LocalDate today, Set<UUID> groupIds) {
    int enrolledTotal = groupIds.size();
    if (enrolledTotal == 0) {
      return new DashboardAttendance(0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    }
    List<StaffAttendance> todayRows =
        attendance.findByDay(today).stream().filter(row -> groupIds.contains(row.getPersonId())).toList();
    int present = (int) todayRows.stream().filter(StaffAttendance::isPresent).count();
    int absent = (int) todayRows.stream().filter(row -> !row.isPresent()).count();
    int pending = Math.max(0, enrolledTotal - todayRows.size());
    return buildAttendance(enrolledTotal, present, absent, 0, pending, todayRows.size());
  }

  private static DashboardFees emptyFees() {
    return new DashboardFees(
        BigDecimal.ZERO,
        BigDecimal.ZERO,
        BigDecimal.ZERO,
        BigDecimal.ZERO,
        0,
        0,
        BigDecimal.ZERO,
        BigDecimal.ZERO,
        BigDecimal.ZERO,
        0,
        0,
        0,
        0,
        0,
        0,
        BigDecimal.ZERO,
        0,
        0,
        0);
  }

  private static String academicYear(LocalDate day) {
    int year = day.getMonthValue() >= 4 ? day.getYear() : day.getYear() - 1;
    return year + "-" + String.valueOf(year + 1).substring(2);
  }

  private static DashboardSummary summary(
      DashboardCounts counts, DashboardAttendance students, DashboardAttendance teachers, DashboardFees fees) {
    return new DashboardSummary(
        counts.students(),
        counts.teachers(),
        students.presentPercent(),
        teachers.presentPercent(),
        fees.paid(),
        fees.pending());
  }

  private DashboardCounts counts() {
    int students = safeSize(identity.byRole(Role.STUDENT));
    int teachers = Math.max(safeSize(identity.byRole(Role.TEACHER)), (int) onboarding.count());
    int admissionRows = (int) admissions.count();
    int classRows = (int) classes.count();
    return new DashboardCounts(students, teachers, admissionRows, classRows);
  }

  private DashboardAttendance attendanceForGroup(
      LocalDate today,
      Set<UUID> groupIds,
      int samplePresent,
      int sampleAbsent,
      int sampleLeave,
      int samplePending) {
    int enrolledTotal = groupIds.size();
    if (enrolledTotal == 0) {
      return new DashboardAttendance(0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    }
    List<StaffAttendance> todayRows =
        attendance.findByDay(today).stream().filter(row -> groupIds.contains(row.getPersonId())).toList();
    int marked = todayRows.size();
    if (marked > 0) {
      int present = (int) todayRows.stream().filter(StaffAttendance::isPresent).count();
      int absent = marked - present;
      int pending = Math.max(0, enrolledTotal - marked);
      int leave = 0;
      return buildAttendance(enrolledTotal, present, absent, leave, pending, marked);
    }
    return sampleAttendance(enrolledTotal, samplePresent, sampleAbsent, sampleLeave, samplePending);
  }

  private static DashboardAttendance buildAttendance(
      int enrolledTotal, int present, int absent, int leave, int pending, int marked) {
    int presentPct = percent(present, enrolledTotal);
    int absentPct = percent(absent, enrolledTotal);
    int leavePct = percent(leave, enrolledTotal);
    int pendingPct = Math.max(0, 100 - presentPct - absentPct - leavePct);
    return new DashboardAttendance(
        presentPct,
        absentPct,
        leavePct,
        pendingPct,
        enrolledTotal,
        present,
        absent,
        leave,
        pending,
        marked);
  }

  private static DashboardAttendance sampleAttendance(
      int enrolledTotal, int presentPct, int absentPct, int leavePct, int pendingPct) {
    int present = percentCount(enrolledTotal, presentPct);
    int absent = percentCount(enrolledTotal, absentPct);
    int leave = percentCount(enrolledTotal, leavePct);
    int pending = Math.max(0, enrolledTotal - present - absent - leave);
    return new DashboardAttendance(
        presentPct,
        absentPct,
        leavePct,
        pendingPct,
        enrolledTotal,
        present,
        absent,
        leave,
        pending,
        present + absent + leave);
  }

  private static int percentCount(int whole, int pct) {
    return BigDecimal.valueOf(whole)
        .multiply(BigDecimal.valueOf(pct))
        .divide(BigDecimal.valueOf(100), 0, RoundingMode.HALF_UP)
        .intValue();
  }

  private DashboardFees feeTotals() {
    List<StudentFeeAccount> accounts = feeAccounts.findAll();
    BigDecimal total = BigDecimal.ZERO;
    BigDecimal fullPaid = BigDecimal.ZERO;
    BigDecimal partialPaid = BigDecimal.ZERO;
    BigDecimal pendingFees = BigDecimal.ZERO;
    int fullPaidStudents = 0;
    int partialPaidStudents = 0;
    int pendingStudents = 0;
    int overdueStudents = 0;
    BigDecimal overdueFees = BigDecimal.ZERO;
    for (StudentFeeAccount row : accounts) {
      total = total.add(row.getNetFee());
      String status = row.getPaymentStatus() == null ? "PENDING" : row.getPaymentStatus().trim().toUpperCase();
      if ("PAID".equals(status)) {
        fullPaid = fullPaid.add(row.getAmountReceived().max(row.getNetFee()));
        fullPaidStudents++;
      } else if ("PARTIAL".equals(status)) {
        partialPaid = partialPaid.add(row.getAmountReceived());
        pendingFees = pendingFees.add(row.getOutstanding().max(BigDecimal.ZERO));
        partialPaidStudents++;
      } else {
        BigDecimal outstanding = row.getOutstanding().max(row.getNetFee());
        pendingFees = pendingFees.add(outstanding);
        pendingStudents++;
        if ("UNPAID".equals(status) || "OVERDUE".equals(status)) {
          overdueFees = overdueFees.add(outstanding);
          overdueStudents++;
        }
      }
    }
    for (StudentFee row : fees.findAll()) {
      total = total.add(row.getAmount());
      if (row.isPaid()) {
        fullPaid = fullPaid.add(row.getAmount());
      } else {
        pendingFees = pendingFees.add(row.getAmount());
        pendingStudents++;
        overdueFees = overdueFees.add(row.getAmount());
        overdueStudents++;
      }
    }
    if (total.signum() <= 0) {
      return sampleFees();
    }
    BigDecimal paid = fullPaid.add(partialPaid);
    BigDecimal overdue = pendingFees;
    int paidPct = percent(paid, total);
    int pendingPct = percent(pendingFees, total);
    int fullPct = percent(fullPaid, total);
    int partialPct = percent(partialPaid, total);
    int pendingOnlyPct = Math.max(0, 100 - fullPct - partialPct);
    int overduePct = percent(overdueFees, total);
    int totalAccounts = fullPaidStudents + partialPaidStudents + pendingStudents;
    return new DashboardFees(
        total,
        paid,
        overdueFees,
        pendingFees,
        paidPct,
        pendingPct,
        fullPaid,
        partialPaid,
        pendingFees,
        fullPct,
        partialPct,
        pendingOnlyPct,
        fullPaidStudents,
        partialPaidStudents,
        pendingStudents,
        overdueFees,
        overduePct,
        overdueStudents,
        Math.max(totalAccounts, fullPaidStudents + partialPaidStudents + pendingStudents));
  }

  private static DashboardFees sampleFees() {
    BigDecimal total = new BigDecimal("48500");
    BigDecimal fullPaid = new BigDecimal("36200");
    BigDecimal partial = new BigDecimal("8100");
    BigDecimal pending = new BigDecimal("2800");
    BigDecimal overdue = new BigDecimal("1400");
    return new DashboardFees(
        total,
        fullPaid.add(partial),
        overdue,
        pending,
        75,
        25,
        fullPaid,
        partial,
        pending,
        75,
        17,
        6,
        28,
        6,
        4,
        overdue,
        3,
        2,
        38);
  }

  private static int percent(BigDecimal part, BigDecimal whole) {
    if (whole.signum() <= 0) {
      return 0;
    }
    return part.multiply(BigDecimal.valueOf(100)).divide(whole, 0, RoundingMode.HALF_UP).intValue();
  }

  private DashboardExams examSummary() {
    List<StaffPerformance> rows = performance.findAll();
    if (rows.isEmpty()) {
      return new DashboardExams(0, 0, 0, defaultExamBars());
    }
    double avgRating = rows.stream().mapToInt(StaffPerformance::getRating).average().orElse(0);
    int average = (int) Math.round(avgRating / 5.0 * 100);
    int passRate = Math.min(100, average + 8);
    int failed = Math.max(0, 100 - passRate - 2);
    return new DashboardExams(average, passRate, failed, subjectBars());
  }

  private List<DashboardSubjectBar> subjectBars() {
    Map<String, Long> grouped =
        subjects.findAll().stream().collect(Collectors.groupingBy(TeacherSubject::getSubjectName, Collectors.counting()));
    if (grouped.isEmpty()) {
      return defaultExamBars();
    }
    List<DashboardSubjectBar> bars = new ArrayList<>();
    for (var entry : grouped.entrySet().stream().limit(3).toList()) {
      long weight = Math.max(1, entry.getValue());
      int base = (int) Math.min(95, 55 + weight * 8);
      bars.add(new DashboardSubjectBar(entry.getKey(), base, Math.max(40, base - 12), Math.max(35, base - 20)));
    }
    return bars;
  }

  private List<DashboardSubjectBar> defaultExamBars() {
    return List.of(
        new DashboardSubjectBar("Math", 78, 65, 72),
        new DashboardSubjectBar("Science", 82, 70, 68),
        new DashboardSubjectBar("History", 74, 62, 66));
  }

  private List<DashboardTimetableRow> timetable(AuthenticatedUser user) {
    List<ClassPeriod> source = user.role().isAdmin()
        ? periods.findAll()
        : periods.findByTeacherIdOrderByStartTimeAsc(user.id());
    List<ClassPeriod> all = source.stream().sorted(Comparator.comparing(ClassPeriod::getStartTime)).toList();
    if (all.isEmpty()) {
      return user.role().isAdmin() ? defaultTimetable() : List.of();
    }
    Map<String, List<ClassPeriod>> slots = new LinkedHashMap<>();
    for (ClassPeriod row : all) {
      String key = row.getStartTime() + "-" + row.getEndTime();
      slots.computeIfAbsent(key, ignored -> new ArrayList<>()).add(row);
    }
    List<DashboardTimetableRow> rows = new ArrayList<>();
    boolean lunchAdded = false;
    for (var entry : slots.entrySet()) {
      String[] parts = entry.getKey().split("-");
      String label = formatSlotLabel(parts[0], parts.length > 1 ? parts[1] : parts[0]);
      if (!lunchAdded && parts[0].compareTo("12:00") >= 0) {
        rows.add(new DashboardTimetableRow("12:00 PM - 1:00 PM", "Lunch Break", "", "", "", "", true));
        lunchAdded = true;
      }
      List<String> names = entry.getValue().stream().map(ClassPeriod::getSubjectName).distinct().toList();
      rows.add(
          new DashboardTimetableRow(
              label,
              cell(names, 0),
              cell(names, 1),
              cell(names, 2),
              cell(names, 3),
              cell(names, 4),
              false));
    }
    if (!lunchAdded) {
      rows.add(new DashboardTimetableRow("12:00 PM - 1:00 PM", "Lunch Break", "", "", "", "", true));
    }
    return rows;
  }

  private List<DashboardTimetableRow> defaultTimetable() {
    return List.of(
        new DashboardTimetableRow("8:00 AM - 9:00 AM", "Math", "English", "Science", "Math", "English", false),
        new DashboardTimetableRow("9:00 AM - 10:00 AM", "Science", "Math", "English", "History", "Science", false),
        new DashboardTimetableRow("10:00 AM - 11:00 AM", "English", "Science", "Math", "Biology", "Math", false),
        new DashboardTimetableRow("11:00 AM - 12:00 PM", "History", "Geography", "Computer", "English", "Art", false),
        new DashboardTimetableRow("12:00 PM - 1:00 PM", "Lunch Break", "", "", "", "", true),
        new DashboardTimetableRow("1:00 PM - 2:00 PM", "Biology", "History", "Geography", "Physics", "Computer", false),
        new DashboardTimetableRow("2:00 PM - 3:00 PM", "Computer", "Art", "Physics", "Math", "English", false));
  }

  private static String cell(List<String> names, int index) {
    if (names.isEmpty()) {
      return "—";
    }
    return names.get(index % names.size());
  }

  private static String formatSlotLabel(String start, String end) {
    try {
      LocalTime s = LocalTime.parse(start, SLOT_KEY);
      LocalTime e = LocalTime.parse(end, SLOT_KEY);
      return s.format(DISPLAY_TIME) + " - " + e.format(DISPLAY_TIME);
    } catch (RuntimeException ex) {
      return start + " - " + end;
    }
  }

  private static int percent(int part, int whole) {
    if (whole <= 0) {
      return 0;
    }
    return BigDecimal.valueOf(part * 100L).divide(BigDecimal.valueOf(whole), 0, RoundingMode.HALF_UP).intValue();
  }

  private static int safeSize(List<?> rows) {
    return rows == null ? 0 : rows.size();
  }
}
