package com.fairyland.academic.service;

import com.fairyland.academic.domain.HrmAttendance;
import com.fairyland.academic.domain.HrmAttendanceCorrection;
import com.fairyland.academic.domain.HrmHoliday;
import com.fairyland.academic.domain.HrmLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.AdminAttendanceRow;
import com.fairyland.academic.dto.HrmDtos.AdminOverview;
import com.fairyland.academic.dto.HrmDtos.AttendanceCorrectionRequest;
import com.fairyland.academic.dto.HrmDtos.AttendanceCorrectionView;
import com.fairyland.academic.dto.HrmDtos.CorrectionDecisionRequest;
import com.fairyland.academic.dto.HrmDtos.DailyAttendanceBoard;
import com.fairyland.academic.dto.HrmDtos.DepartmentStat;
import com.fairyland.academic.dto.HrmDtos.LeaveCalendarBoard;
import com.fairyland.academic.dto.HrmDtos.LeaveCalendarDay;
import com.fairyland.academic.dto.HrmDtos.LeaveView;
import com.fairyland.academic.dto.HrmDtos.MonthlyEmployeeRow;
import com.fairyland.academic.dto.HrmDtos.MonthlyRegister;
import com.fairyland.academic.repo.HrmAttendanceCorrectionRepository;
import com.fairyland.academic.repo.HrmAttendanceRepository;
import com.fairyland.academic.repo.HrmHolidayRepository;
import com.fairyland.academic.repo.HrmLeaveRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class HrmAdminService {
  private static final LocalTime LATE_AFTER = LocalTime.of(9, 0);
  private static final LocalTime EARLY_BEFORE = LocalTime.of(16, 0);

  private final IdentityClient identity;
  private final HrmAttendanceRepository attendance;
  private final HrmLeaveRepository leave;
  private final HrmHolidayRepository holidays;
  private final HrmLeaveAdminService leaveAdmin;
  private final HrmAttendanceCorrectionRepository corrections;

  @Autowired
  public HrmAdminService(
      IdentityClient identity,
      HrmAttendanceRepository attendance,
      HrmLeaveRepository leave,
      HrmHolidayRepository holidays,
      HrmLeaveAdminService leaveAdmin,
      HrmAttendanceCorrectionRepository corrections) {
    this.identity = identity;
    this.attendance = attendance;
    this.leave = leave;
    this.holidays = holidays;
    this.leaveAdmin = leaveAdmin;
    this.corrections = corrections;
  }

  public AdminOverview overview(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    LocalDate today = LocalDate.now();
    DailyAttendanceBoard board = daily(user, today);
    List<LeaveView> all = leave.findAllByOrderByCreatedAtDesc().stream().map(row -> leaveAdmin.toView(row, false)).toList();
    List<LeaveView> pending = all.stream().filter(item -> "Pending".equals(item.status())).toList();
    List<LeaveView> onLeave = all.stream()
        .filter(item -> "Approved".equals(item.status()) || "PartiallyApproved".equals(item.status()))
        .filter(item -> covers(item, today))
        .toList();
    List<LeaveView> upcoming = all.stream()
        .filter(item -> "Approved".equals(item.status()) || "Pending".equals(item.status()))
        .filter(item -> item.fromDate() != null && item.fromDate().isAfter(today) && !item.fromDate().isAfter(today.plusDays(14)))
        .toList();
    Map<String, int[]> dept = new HashMap<>();
    for (AdminAttendanceRow row : board.rows()) {
      int[] n = dept.computeIfAbsent(row.department(), key -> new int[4]);
      n[0]++;
      if ("Present".equals(row.status()) || "Late".equals(row.status()) || "Half Day".equals(row.status())) n[1]++;
      if ("On Leave".equals(row.status()) || "Half Day Leave".equals(row.status())) n[2]++;
      if ("Absent".equals(row.status())) n[3]++;
    }
    List<DepartmentStat> departments = new ArrayList<>();
    dept.forEach((name, n) -> departments.add(new DepartmentStat(name, n[0], n[1], n[2], n[3])));
    int missing = (int) board.rows().stream().filter(row -> row.inTime() != null && row.outTime() == null).count();
    int early = (int) board.rows().stream().filter(row -> row.outTime() != null && row.outTime().isBefore(EARLY_BEFORE)).count();
    return new AdminOverview(
        board.rows().size(),
        board.present(),
        board.absent(),
        board.onLeave(),
        board.late(),
        early,
        pending.size(),
        missing,
        (int) board.rows().stream().filter(row -> "Weekly Off".equals(row.status())).count(),
        (int) board.rows().stream().filter(row -> "Holiday".equals(row.status())).count(),
        board.rows(),
        pending.stream().limit(12).toList(),
        onLeave,
        upcoming,
        departments);
  }

  public DailyAttendanceBoard daily(AuthenticatedUser user, LocalDate day) {
    AccessGuard.requireAdmin(user);
    LocalDate target = day == null ? LocalDate.now() : day;
    Set<LocalDate> holidaySet = holidayDates();
    Map<UUID, HrmAttendance> byPerson = new HashMap<>();
    for (HrmAttendance row : attendance.findByDay(target)) {
      byPerson.put(row.getPersonId(), row);
    }
    Set<UUID> onLeave = leavePeopleOn(target);
    List<AdminAttendanceRow> rows = new ArrayList<>();
    int present = 0;
    int absent = 0;
    int leaveCount = 0;
    int late = 0;
    for (UserInfo staff : staff()) {
      HrmAttendance log = byPerson.get(staff.id());
      String status = statusFor(target, log, holidaySet.contains(target), onLeave.contains(staff.id()));
      LocalTime in = log == null ? null : log.getInTime();
      LocalTime out = log == null ? null : log.getOutTime();
      if (("Present".equals(status) || "Late".equals(status)) && in != null && in.isAfter(LATE_AFTER)) {
        status = "Late";
        late++;
      }
      if ("Present".equals(status) || "Late".equals(status) || "Half Day".equals(status)) present++;
      if ("Absent".equals(status)) absent++;
      if ("On Leave".equals(status) || "Half Day Leave".equals(status)) leaveCount++;
      rows.add(new AdminAttendanceRow(
          staff.id(),
          staff.publicId(),
          label(staff),
          staff.role() == null ? "STAFF" : staff.role().name(),
          HrmLeaveAdminService.departmentFor(staff.role()),
          designation(staff.role()),
          in,
          out,
          worked(log),
          status,
          source(log)));
    }
    return new DailyAttendanceBoard(target, present, absent, leaveCount, late, rows);
  }

  public MonthlyRegister monthly(AuthenticatedUser user, int year, int month) {
    AccessGuard.requireAdmin(user);
    YearMonth ym = YearMonth.of(year, month);
    LocalDate start = ym.atDay(1);
    LocalDate end = ym.atEndOfMonth();
    Set<LocalDate> holidaySet = holidayDates();
    Map<UUID, Map<LocalDate, HrmAttendance>> logs = new HashMap<>();
    for (HrmAttendance row : attendance.findByDayBetween(start, end)) {
      logs.computeIfAbsent(row.getPersonId(), key -> new HashMap<>()).put(row.getDay(), row);
    }
    Map<UUID, Set<LocalDate>> leaveDays = leaveDaysBetween(start, end);
    List<LocalDate> days = new ArrayList<>();
    for (LocalDate d = start; !d.isAfter(end); d = d.plusDays(1)) days.add(d);
    List<MonthlyEmployeeRow> employees = new ArrayList<>();
    for (UserInfo staff : staff()) {
      List<String> codes = new ArrayList<>();
      int present = 0;
      int absent = 0;
      int leaveCount = 0;
      int late = 0;
      int weeklyOff = 0;
      int holiday = 0;
      int working = 0;
      Map<LocalDate, HrmAttendance> personLogs = logs.getOrDefault(staff.id(), Map.of());
      Set<LocalDate> personLeave = leaveDays.getOrDefault(staff.id(), Set.of());
      for (LocalDate d : days) {
        HrmAttendance log = personLogs.get(d);
        String status = statusFor(d, log, holidaySet.contains(d), personLeave.contains(d));
        if (("Present".equals(status) || "Late".equals(status)) && log != null && log.getInTime() != null && log.getInTime().isAfter(LATE_AFTER)) {
          status = "Late";
        }
        codes.add(code(status));
        switch (status) {
          case "Present" -> { present++; working++; }
          case "Late" -> { present++; late++; working++; }
          case "Half Day", "Half Day Leave" -> { present++; leaveCount++; working++; }
          case "Absent" -> { absent++; working++; }
          case "On Leave" -> { leaveCount++; working++; }
          case "Weekly Off" -> weeklyOff++;
          case "Holiday" -> holiday++;
          default -> { }
        }
      }
      int percent = working == 0 ? 0 : (int) Math.round(100.0 * present / working);
      employees.add(new MonthlyEmployeeRow(
          staff.id(),
          label(staff),
          HrmLeaveAdminService.departmentFor(staff.role()),
          designation(staff.role()),
          codes,
          present,
          absent,
          leaveCount,
          late,
          weeklyOff,
          holiday,
          percent));
    }
    return new MonthlyRegister(year, month, days, employees);
  }

  public LeaveCalendarBoard calendar(AuthenticatedUser user, int year, int month) {
    AccessGuard.requireAdmin(user);
    YearMonth ym = YearMonth.of(year, month);
    LocalDate start = ym.atDay(1);
    LocalDate end = ym.atEndOfMonth();
    List<LeaveView> items = leave.findAllByOrderByCreatedAtDesc().stream()
        .map(row -> leaveAdmin.toView(row, false))
        .filter(item -> item.fromDate() != null && item.toDate() != null && !item.toDate().isBefore(start) && !item.fromDate().isAfter(end))
        .toList();
    List<LeaveCalendarDay> days = new ArrayList<>();
    for (LocalDate d = start; !d.isAfter(end); d = d.plusDays(1)) {
      LocalDate day = d;
      List<LeaveView> onDay = items.stream().filter(item -> covers(item, day)).toList();
      int approved = (int) onDay.stream().filter(item -> "Approved".equals(item.status()) || "PartiallyApproved".equals(item.status())).count();
      int pending = (int) onDay.stream().filter(item -> "Pending".equals(item.status())).count();
      days.add(new LeaveCalendarDay(day, approved, pending, onDay));
    }
    return new LeaveCalendarBoard(year, month, days);
  }

  public List<AttendanceCorrectionView> corrections(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return corrections.findAllByOrderByCreatedAtDesc().stream().map(this::correctionView).toList();
  }

  public List<AttendanceCorrectionView> myCorrections(AuthenticatedUser user) {
    return corrections.findByPersonIdOrderByCreatedAtDesc(user.id()).stream().map(this::correctionView).toList();
  }

  @Transactional
  public AttendanceCorrectionView requestCorrection(AuthenticatedUser user, AttendanceCorrectionRequest body) {
    if (body == null || body.day() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the date to correct");
    }
    if (body.requestedIn() == null && body.requestedOut() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the actual check-in or check-out time");
    }
    HrmAttendanceCorrection row = new HrmAttendanceCorrection();
    row.setPersonId(user.id());
    row.setPersonName(user.fullName() == null || user.fullName().isBlank() ? user.email() : user.fullName());
    row.setDay(body.day());
    row.setRequestedIn(body.requestedIn());
    row.setRequestedOut(body.requestedOut());
    row.setReason(body.reason());
    row.setStatus("Pending");
    return correctionView(corrections.save(row));
  }

  @Transactional
  public AttendanceCorrectionView decideCorrection(AuthenticatedUser user, UUID id, CorrectionDecisionRequest body) {
    AccessGuard.requireAdmin(user);
    HrmAttendanceCorrection row = corrections.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Correction request not found"));
    if (!"Pending".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This correction was already reviewed");
    }
    String status = body == null || body.status() == null ? "Rejected" : body.status();
    if (!"Approved".equals(status) && !"Rejected".equals(status)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Approve or reject the correction");
    }
    row.setStatus(status);
    row.setAdminRemarks(body == null ? null : body.remarks());
    if ("Approved".equals(status)) {
      HrmAttendance log = attendance.findByPersonIdAndDay(row.getPersonId(), row.getDay()).orElseGet(() -> {
        HrmAttendance created = new HrmAttendance();
        created.setPersonId(row.getPersonId());
        created.setDay(row.getDay());
        created.setStatus("Present");
        return created;
      });
      if (row.getRequestedIn() != null) log.setInTime(row.getRequestedIn());
      if (row.getRequestedOut() != null) log.setOutTime(row.getRequestedOut());
      if (log.getInTime() != null) log.setStatus("Present");
      log.setVerificationNote("Corrected by HR: " + (row.getAdminRemarks() == null ? row.getReason() : row.getAdminRemarks()));
      attendance.save(log);
    }
    return correctionView(corrections.save(row));
  }

  private List<UserInfo> staff() {
    List<UserInfo> rows = new ArrayList<>();
    rows.addAll(safeRole(Role.TEACHER));
    rows.addAll(safeRole(Role.ADMIN));
    rows.addAll(safeRole(Role.SUPER_ADMIN));
    Map<UUID, UserInfo> unique = new HashMap<>();
    for (UserInfo row : rows) unique.put(row.id(), row);
    return new ArrayList<>(unique.values());
  }

  private List<UserInfo> safeRole(Role role) {
    try {
      return identity.byRole(role);
    } catch (Exception ignored) {
      return List.of();
    }
  }

  private Set<LocalDate> holidayDates() {
    Set<LocalDate> dates = new HashSet<>();
    for (HrmHoliday row : holidays.findAllByOrderByHolidayDateAsc()) {
      if (row.getHolidayDate() != null) dates.add(row.getHolidayDate());
    }
    return dates;
  }

  private Set<UUID> leavePeopleOn(LocalDate day) {
    Set<UUID> ids = new HashSet<>();
    for (HrmLeaveRequest row : leave.findAllByOrderByCreatedAtDesc()) {
      if (!"Approved".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus())) continue;
      LocalDate from = row.getApprovedFromDate() == null ? row.getFromDate() : row.getApprovedFromDate();
      LocalDate to = row.getApprovedToDate() == null ? row.getToDate() : row.getApprovedToDate();
      if (from != null && to != null && !day.isBefore(from) && !day.isAfter(to)) ids.add(row.getPersonId());
    }
    return ids;
  }

  private Map<UUID, Set<LocalDate>> leaveDaysBetween(LocalDate start, LocalDate end) {
    Map<UUID, Set<LocalDate>> map = new HashMap<>();
    for (HrmLeaveRequest row : leave.findAllByOrderByCreatedAtDesc()) {
      if (!"Approved".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus())) continue;
      LocalDate from = row.getApprovedFromDate() == null ? row.getFromDate() : row.getApprovedFromDate();
      LocalDate to = row.getApprovedToDate() == null ? row.getToDate() : row.getApprovedToDate();
      if (from == null || to == null || to.isBefore(start) || from.isAfter(end)) continue;
      LocalDate cursor = from.isBefore(start) ? start : from;
      LocalDate last = to.isAfter(end) ? end : to;
      for (LocalDate d = cursor; !d.isAfter(last); d = d.plusDays(1)) {
        map.computeIfAbsent(row.getPersonId(), key -> new HashSet<>()).add(d);
      }
    }
    return map;
  }

  private static boolean covers(LeaveView item, LocalDate day) {
    LocalDate from = item.approvedFromDate() == null ? item.fromDate() : item.approvedFromDate();
    LocalDate to = item.approvedToDate() == null ? item.toDate() : item.approvedToDate();
    if ("Pending".equals(item.status())) {
      from = item.fromDate();
      to = item.toDate();
    }
    return from != null && to != null && !day.isBefore(from) && !day.isAfter(to);
  }

  private static String statusFor(LocalDate day, HrmAttendance log, boolean holiday, boolean onLeave) {
    if (holiday) return "Holiday";
    if (day.getDayOfWeek() == DayOfWeek.SATURDAY || day.getDayOfWeek() == DayOfWeek.SUNDAY) return "Weekly Off";
    if (onLeave) return "On Leave";
    if (log == null) return "Absent";
    if (log.getStatus() != null && !log.getStatus().isBlank()) return log.getStatus();
    return log.getInTime() == null ? "Absent" : "Present";
  }

  private static String code(String status) {
    return switch (status) {
      case "Present" -> "P";
      case "Absent" -> "A";
      case "On Leave" -> "L";
      case "Half Day", "Half Day Leave" -> "HL";
      case "Weekly Off" -> "WO";
      case "Holiday" -> "H";
      case "Late" -> "Lte";
      case "Official Duty" -> "OD";
      default -> status == null || status.isBlank() ? "—" : status.substring(0, Math.min(2, status.length())).toUpperCase();
    };
  }

  private static int worked(HrmAttendance log) {
    if (log == null || log.getInTime() == null) return 0;
    LocalTime end = log.getOutTime() == null ? log.getInTime() : log.getOutTime();
    return (int) Math.max(0, Duration.between(log.getInTime(), end).toMinutes());
  }

  private static String source(HrmAttendance log) {
    if (log == null) return "—";
    if (Boolean.TRUE.equals(log.getLocationVerified())) return "GPS";
    if (Boolean.TRUE.equals(log.getWifiVerified())) return "Wi-Fi";
    return "Web";
  }

  private static String label(UserInfo user) {
    if (user.fullName() != null && !user.fullName().isBlank()) return user.fullName();
    return user.email();
  }

  private static String designation(Role role) {
    if (role == Role.TEACHER) return "Teacher";
    if (role == Role.SUPER_ADMIN) return "Super Admin";
    if (role == Role.ADMIN) return "Administrator";
    return "Staff";
  }

  private AttendanceCorrectionView correctionView(HrmAttendanceCorrection row) {
    return new AttendanceCorrectionView(
        row.getId(),
        row.getPersonId(),
        row.getPersonName(),
        row.getDay(),
        row.getRequestedIn(),
        row.getRequestedOut(),
        row.getReason(),
        row.getStatus(),
        row.getAdminRemarks(),
        row.getCreatedAt());
  }
}
