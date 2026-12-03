package com.fairyland.academic.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public final class HrmDtos {
  private HrmDtos() {}

  public record LeaveRequest(
      String leaveType,
      LocalDate fromDate,
      LocalDate toDate,
      String reason,
      String duration,
      String contactDetails,
      String handoverNotes) {}

  public record PolicyRequest(String name, Integer days) {}

  public record AnnouncementRequest(String title, String body) {}

  public record WfhRequest(LocalDate fromDate, LocalDate toDate, String note, String notifyTo) {}

  public record HolidayRequest(LocalDate holidayDate, String reason) {}

  public record PostRequest(String body) {}

  public record ReviewRequest(LocalDate reviewDate, Integer rating, String strengths, String improvements, String managerRemarks) {}

  public record ObjectiveRequest(
      String title,
      String objectiveType,
      String timeframe,
      String status,
      Integer weightPercent,
      String visibility,
      LocalDate dueDate,
      Integer progressPercent,
      Integer targetPercent,
      String tags,
      String keyResults,
      String initiatives) {}

  public record ObjectiveProgressRequest(Integer progressPercent) {}

  public record ObjectiveView(
      UUID id,
      String title,
      String objectiveType,
      String timeframe,
      String status,
      int weightPercent,
      String visibility,
      String ownerName,
      String ownerInitials,
      LocalDate dueDate,
      int progressPercent,
      int targetPercent,
      int keyResultCount,
      int initiativeCount,
      String tags,
      String keyResults,
      String initiatives,
      Instant createdAt) {}

  public record ObjectivesBoardView(
      String employeeName,
      int averageProgress,
      int notStarted,
      int onTrack,
      int atRisk,
      int closed,
      int needsAttention,
      List<String> timeframes,
      List<ObjectiveView> objectives) {}

  public record DecisionRequest(String status, String remarks) {}

  public record PartialApproveRequest(LocalDate approvedFrom, LocalDate approvedTo, String remarks) {}

  public record RejectLeaveRequest(String remarks) {}

  public record CancelApprovedLeaveRequest(String remarks) {}

  public record EditLeaveRequest(LocalDate fromDate, LocalDate toDate, String leaveType, String reason, String remarks) {}

  public record ReopenLeaveRequest(String remarks) {}

  public record LeaveDayView(LocalDate day, String dayStatus) {}

  public record LeaveAuditView(
      UUID id,
      String action,
      String actorName,
      String actorRole,
      boolean adminOverride,
      String previousStatus,
      String newStatus,
      LocalDate previousFromDate,
      LocalDate previousToDate,
      LocalDate newFromDate,
      LocalDate newToDate,
      String reason,
      boolean notifiedEmployee,
      boolean notifiedManager,
      Instant createdAt) {}

  public record BalanceView(String leaveType, int quota, int used, int available) {}

  public record AttendanceView(
      UUID id,
      LocalDate day,
      LocalTime inTime,
      LocalTime outTime,
      String status,
      int workedMinutes,
      int shiftMinutes,
      int workedPercent,
      Double checkInLatitude,
      Double checkInLongitude,
      Integer serverDistanceMeters,
      Boolean locationVerified,
      Double checkOutLatitude,
      Double checkOutLongitude,
      Integer checkOutDistanceMeters,
      Boolean checkOutLocationVerified,
      String verificationNote) {}

  public record AttendanceAdjustRequest(LocalDate day, LocalTime inTime, LocalTime outTime, String note) {}

  public record AttendanceDayRequest(LocalDate day) {}

  public record AttendanceSiteView(
      String schoolName,
      double latitude,
      double longitude,
      int radiusMeters,
      boolean wifiVerificationRequired,
      List<String> allowedWifiSsids,
      boolean campusIpVerificationEnabled,
      boolean clockedInToday,
      LocalTime inTime,
      LocalTime outTime,
      String verificationDisclaimer) {}

  public record CampusSiteView(
      String schoolName,
      double latitude,
      double longitude,
      int radiusMeters,
      boolean saved,
      Instant updatedAt,
      String updatedBy) {}

  public record CampusSiteRequest(String schoolName, Double latitude, Double longitude, Integer radiusMeters) {}

  public record ClockInRequest(
      Double latitude, Double longitude, String wifiHandshakeToken, String reportedWifiSsid) {}

  public record ClockOutRequest(Double latitude, Double longitude) {}

  public record WifiHandshakeRequest(String reportedWifiSsid, String clientPlatform) {}

  public record WifiHandshakeResponse(boolean verified, String handshakeToken, String message) {}

  public record LeaveView(
      UUID id,
      UUID personId,
      String personName,
      String leaveType,
      LocalDate fromDate,
      LocalDate toDate,
      String reason,
      String status,
      String approverRemarks,
      Instant createdAt,
      String publicCode,
      String department,
      LocalDate originalFromDate,
      LocalDate originalToDate,
      LocalDate approvedFromDate,
      LocalDate approvedToDate,
      int requestedDays,
      int approvedDays,
      String managerStatus,
      String managerRemarks,
      String managerName,
      boolean adminOverride,
      List<LeaveDayView> days,
      List<LeaveAuditView> history,
      String duration,
      String contactDetails,
      String handoverNotes) {}

  public record AdminOverview(
      int totalEmployees,
      int presentToday,
      int absentToday,
      int onLeaveToday,
      int lateArrivals,
      int earlyDepartures,
      int pendingLeave,
      int missingPunches,
      int weeklyOffs,
      int holidaysToday,
      List<AdminAttendanceRow> today,
      List<LeaveView> pendingRequests,
      List<LeaveView> onLeave,
      List<LeaveView> upcomingLeaves,
      List<DepartmentStat> departments) {}

  public record DepartmentStat(String department, int employees, int present, int onLeave, int absent) {}

  public record AdminAttendanceRow(
      UUID personId,
      String publicId,
      String name,
      String role,
      String department,
      String designation,
      LocalTime inTime,
      LocalTime outTime,
      int workedMinutes,
      String status,
      String source) {}

  public record DailyAttendanceBoard(LocalDate day, int present, int absent, int onLeave, int late, List<AdminAttendanceRow> rows) {}

  public record MonthlyRegister(
      int year,
      int month,
      List<LocalDate> days,
      List<MonthlyEmployeeRow> employees) {}

  public record MonthlyEmployeeRow(
      UUID personId,
      String name,
      String department,
      String designation,
      List<String> codes,
      int present,
      int absent,
      int leave,
      int late,
      int weeklyOff,
      int holiday,
      int percent) {}

  public record LeaveCalendarBoard(int year, int month, List<LeaveCalendarDay> days) {}

  public record LeaveCalendarDay(LocalDate day, int approved, int pending, List<LeaveView> items) {}

  public record AttendanceCorrectionView(
      UUID id,
      UUID personId,
      String personName,
      LocalDate day,
      LocalTime requestedIn,
      LocalTime requestedOut,
      String reason,
      String status,
      String adminRemarks,
      Instant createdAt) {}

  public record AttendanceCorrectionRequest(LocalDate day, LocalTime requestedIn, LocalTime requestedOut, String reason) {}

  public record CorrectionDecisionRequest(String status, String remarks) {}

  public record LeaveAdminBoard(
      boolean canOverride,
      int pendingCount,
      int approvedCount,
      int partiallyApprovedCount,
      int cancelledCount,
      int rejectedCount,
      List<LeaveView> requests) {}

  public record WfhView(
      UUID id,
      UUID personId,
      String personName,
      LocalDate fromDate,
      LocalDate toDate,
      String note,
      String notifyTo,
      String status,
      String approverRemarks,
      Instant createdAt) {}

  public record HolidayView(UUID id, LocalDate holidayDate, String reason) {}

  public record PostView(UUID id, String authorName, String body, Instant createdAt) {}

  public record ReviewView(
      UUID id,
      LocalDate reviewDate,
      int rating,
      String strengths,
      String improvements,
      String managerRemarks,
      Instant createdAt) {}

  public record HomeView(
      String employeeName,
      boolean approver,
      LocalDate day,
      LocalTime inTime,
      LocalTime outTime,
      int inboxPending,
      List<BalanceView> balances,
      List<HolidayView> holidays,
      List<PostView> posts,
      List<AnnouncementView> announcements) {}

  public record PolicyView(UUID id, String name, int days) {}

  public record AnnouncementView(UUID id, String title, String body, String authorName, Instant createdAt) {}

  public record ManageView(
      List<PolicyView> policies, List<AnnouncementView> announcements, List<LeaveView> leave, boolean canOverride) {}

  public record BoardView(
      String employeeName,
      LocalTime inTime,
      LocalTime outTime,
      List<AttendanceView> logs,
      List<WfhView> requests,
      String teamAvgHours,
      Integer teamOnTimePercent) {}

  public record LeaveBoard(List<BalanceView> balances, List<LeaveView> pending, List<LeaveView> history) {}

  public record InboxView(int pendingCount, List<LeaveView> documents, List<ReviewView> performance, List<WfhView> letters, List<LeaveView> salary) {}

  public record ApproverView(List<LeaveView> leave, List<WfhView> workFromHome) {}
}
