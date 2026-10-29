package com.fairyland.academic.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public final class HrmDtos {
  private HrmDtos() {}

  public record LeaveRequest(String leaveType, LocalDate fromDate, LocalDate toDate, String reason) {}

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
      int workedPercent) {}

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

  public record ClockInRequest(
      Double latitude, Double longitude, String wifiHandshakeToken, String reportedWifiSsid) {}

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
      List<LeaveAuditView> history) {}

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
