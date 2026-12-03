package com.fairyland.academic.service;

import com.fairyland.academic.domain.HrmAttendance;
import com.fairyland.academic.domain.HrmLeaveAudit;
import com.fairyland.academic.domain.HrmLeaveBalanceTx;
import com.fairyland.academic.domain.HrmLeaveDay;
import com.fairyland.academic.domain.HrmLeaveRequest;
import com.fairyland.academic.domain.HrmNotice;
import com.fairyland.academic.domain.MenuRight;
import com.fairyland.academic.dto.HrmDtos.CancelApprovedLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.EditLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.LeaveAdminBoard;
import com.fairyland.academic.dto.HrmDtos.LeaveAuditView;
import com.fairyland.academic.dto.HrmDtos.LeaveDayView;
import com.fairyland.academic.dto.HrmDtos.LeaveView;
import com.fairyland.academic.dto.HrmDtos.PartialApproveRequest;
import com.fairyland.academic.dto.HrmDtos.RejectLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.ReopenLeaveRequest;
import com.fairyland.academic.repo.HrmAttendanceRepository;
import com.fairyland.academic.repo.HrmLeaveAuditRepository;
import com.fairyland.academic.repo.HrmLeaveBalanceTxRepository;
import com.fairyland.academic.repo.HrmLeaveDayRepository;
import com.fairyland.academic.repo.HrmLeaveRepository;
import com.fairyland.academic.repo.HrmNoticeRepository;
import com.fairyland.academic.repo.MenuRightRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class HrmLeaveAdminService {
  public static final String OVERRIDE_KEY = "leave_admin_override";

  private final HrmLeaveRepository leave;
  private final HrmLeaveDayRepository days;
  private final HrmLeaveAuditRepository audit;
  private final HrmLeaveBalanceTxRepository balances;
  private final HrmAttendanceRepository attendance;
  private final HrmNoticeRepository notices;
  private final MenuRightRepository rights;
  private final IdentityClient identity;

  @Autowired
  public HrmLeaveAdminService(
      HrmLeaveRepository leave,
      HrmLeaveDayRepository days,
      HrmLeaveAuditRepository audit,
      HrmLeaveBalanceTxRepository balances,
      HrmAttendanceRepository attendance,
      HrmNoticeRepository notices,
      MenuRightRepository rights,
      IdentityClient identity) {
    this.leave = leave;
    this.days = days;
    this.audit = audit;
    this.balances = balances;
    this.attendance = attendance;
    this.notices = notices;
    this.rights = rights;
    this.identity = identity;
  }

  public boolean canOverride(AuthenticatedUser user) {
    return user != null && user.role() != null && user.role().isAdmin();
  }

  public void requireOverride(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    if (!canOverride(user)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "LEAVE_ADMIN_OVERRIDE is required to manage employee leave");
    }
  }

  @Transactional
  public void onSubmitted(AuthenticatedUser user, HrmLeaveRequest row) {
    ensureDays(row);
    writeAudit(user, row, "Submitted", null, "Pending", row.getFromDate(), row.getToDate(), row.getReason(), false, false);
  }

  @Transactional
  public void onCancelRequested(AuthenticatedUser user, HrmLeaveRequest row) {
    ensureDays(row);
    writeAudit(user, row, "CancelRequested", row.getStatus(), "CancelRequested", row.getFromDate(), row.getToDate(), "Employee requested cancellation", false, false);
    notifyParties(user, row, "Leave cancellation requested", row.getPersonName() + " asked to cancel " + row.getLeaveType() + " leave from " + row.getFromDate() + " to " + row.getToDate(), false);
  }

  @Transactional
  public void onEmployeeCancel(AuthenticatedUser user, HrmLeaveRequest row) {
    ensureDays(row);
    int approvedDays = (int) days.findByRequestIdOrderByDayAsc(row.getId()).stream().filter(item -> "Approved".equals(item.getDayStatus())).count();
    setAllDays(row.getId(), "Cancelled");
    if (approvedDays > 0) {
      creditBalance(row, approvedDays, "Cancelled by employee");
      clearOnLeaveAttendance(row);
    }
    writeAudit(user, row, "Cancelled", row.getStatus(), "Cancelled", row.getFromDate(), row.getToDate(), row.getApproverRemarks(), true, user.role().isAdmin());
  }

  @Transactional
  public LeaveAdminBoard board(AuthenticatedUser user) {
    requireOverride(user);
    List<LeaveView> rows = leave.findAllByOrderByCreatedAtDesc().stream().map(row -> toView(row, false)).toList();
    return new LeaveAdminBoard(
        true,
        count(rows, "Pending"),
        count(rows, "Approved"),
        count(rows, "PartiallyApproved"),
        count(rows, "Cancelled"),
        count(rows, "Rejected"),
        rows);
  }

  @Transactional
  public LeaveView detail(AuthenticatedUser user, UUID id) {
    requireOverride(user);
    return toView(require(id), true);
  }

  @Transactional
  public LeaveView managerDecide(AuthenticatedUser user, UUID id, String status, String remarks) {
    AccessGuard.requireAdmin(user);
    if ("Approved".equals(status)) {
      return completeApprove(user, id, remarks, false);
    }
    RejectLeaveRequest reject = new RejectLeaveRequest(remarks == null || remarks.isBlank() ? "Rejected by manager" : remarks);
    return rejectInternal(user, id, reject, false);
  }

  @Transactional
  public LeaveView approve(AuthenticatedUser user, UUID id, String remarks) {
    requireOverride(user);
    return completeApprove(user, id, remarks, true);
  }

  private LeaveView completeApprove(AuthenticatedUser user, UUID id, String remarks, boolean override) {
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if (!"Pending".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus()) && !"RevisionRequested".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending or partially approved leave can be fully approved");
    }
    String previous = row.getStatus();
    markDays(row.getId(), row.getFromDate(), row.getToDate(), "Approved", "Approved");
    applyApprovedRange(row, row.getFromDate(), row.getToDate());
    recordActor(row, user, remarks, "Approved", previous, override);
    writeAudit(user, row, "Approved", previous, "Approved", row.getFromDate(), row.getToDate(), remarks, true, override);
    markAttendance(row, "On Leave");
    notifyParties(user, row, "Leave approved", fullApproveMessage(row, remarks), override);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView partial(AuthenticatedUser user, UUID id, PartialApproveRequest body) {
    requireOverride(user);
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if (!"Pending".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus()) && !"RevisionRequested".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending leave can be partially approved");
    }
    LocalDate approvedFrom = required(body == null ? null : body.approvedFrom(), "Approved from date is required");
    LocalDate approvedTo = required(body == null ? null : body.approvedTo(), "Approved to date is required");
    if (approvedTo.isBefore(approvedFrom)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Approved to date must be on or after the from date");
    }
    if (approvedFrom.isBefore(row.getFromDate()) || approvedTo.isAfter(row.getToDate())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Approved dates must fall inside the requested range");
    }
    if (approvedFrom.equals(row.getFromDate()) && approvedTo.equals(row.getToDate())) {
      return approve(user, id, body.remarks());
    }
    String previous = row.getStatus();
    String remarks = requiredText(body.remarks(), "Partial approval needs a reason so the employee knows which days were not approved");
    markDays(row.getId(), approvedFrom, approvedTo, "Approved", "NotApproved");
    applyApprovedRange(row, approvedFrom, approvedTo);
    row.setStatus("PartiallyApproved");
    recordActor(row, user, remarks, "PartiallyApproved", previous, true);
    writeAudit(user, row, "PartiallyApproved", previous, "PartiallyApproved", approvedFrom, approvedTo, remarks, true, true);
    markAttendance(row, "On Leave");
    notifyParties(user, row, "Leave partially approved", partialMessage(row, approvedFrom, approvedTo, remarks), true);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView reject(AuthenticatedUser user, UUID id, RejectLeaveRequest body) {
    requireOverride(user);
    return rejectInternal(user, id, body, true);
  }

  private LeaveView rejectInternal(AuthenticatedUser user, UUID id, RejectLeaveRequest body, boolean override) {
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if ("CancelRequested".equals(row.getStatus())) {
      String remarks = requiredText(body == null ? null : body.remarks(), "A reason is required");
      String restore = restoreStatus(row);
      row.setStatus(restore);
      recordActor(row, user, remarks, restore, "CancelRequested", override);
      writeAudit(user, row, "CancellationRejected", "CancelRequested", restore, row.getApprovedFromDate(), row.getApprovedToDate(), remarks, true, override);
      notifyParties(user, row, "Leave cancellation declined", "Your cancellation request was declined. Leave remains " + restore + ". Reason: " + remarks, override);
      return toView(leave.save(row), true);
    }
    if (!"Pending".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus()) && !"RevisionRequested".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending leave can be rejected");
    }
    String remarks = requiredText(body == null ? null : body.remarks(), "A rejection reason is required");
    String previous = row.getStatus();
    setAllDays(row.getId(), "NotApproved");
    row.setApprovedFromDate(null);
    row.setApprovedToDate(null);
    row.setStatus("Rejected");
    recordActor(row, user, remarks, "Rejected", previous, override);
    writeAudit(user, row, "Rejected", previous, "Rejected", null, null, remarks, true, override);
    notifyParties(user, row, "Leave rejected", "Your " + row.getLeaveType() + " leave from " + row.getFromDate() + " to " + row.getToDate() + " was rejected. Reason: " + remarks, override);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView cancelApproved(AuthenticatedUser user, UUID id, CancelApprovedLeaveRequest body) {
    requireOverride(user);
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if (!"Approved".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus()) && !"CancelRequested".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only approved leave can be cancelled by HR");
    }
    String remarks = requiredText(body == null ? null : body.remarks(), "A cancellation reason is required");
    String previous = row.getStatus();
    int approvedDays = (int) days.findByRequestIdOrderByDayAsc(row.getId()).stream().filter(item -> "Approved".equals(item.getDayStatus())).count();
    setAllDays(row.getId(), "Cancelled");
    creditBalance(row, approvedDays, "Cancelled approved leave");
    clearOnLeaveAttendance(row);
    row.setStatus("Cancelled");
    recordActor(row, user, remarks, "Cancelled", previous, true);
    writeAudit(user, row, "Cancelled", previous, "Cancelled", row.getApprovedFromDate(), row.getApprovedToDate(), remarks, true, true);
    notifyParties(user, row, "Approved leave cancelled", "Your approved " + row.getLeaveType() + " leave was cancelled by HR. Reason: " + remarks, true);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView edit(AuthenticatedUser user, UUID id, EditLeaveRequest body) {
    requireOverride(user);
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if ("Cancelled".equals(row.getStatus()) || "Rejected".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Cancelled or rejected leave cannot be edited. Reopen it first.");
    }
    LocalDate from = required(body == null ? null : body.fromDate(), "From date is required");
    LocalDate to = required(body == null ? null : body.toDate(), "To date is required");
    if (to.isBefore(from)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "To date must be on or after From date");
    }
    String remarks = requiredText(body.remarks(), "An edit reason is required for the audit history");
    String previous = row.getStatus();
    LocalDate previousFrom = row.getFromDate();
    LocalDate previousTo = row.getToDate();
    if (row.getOriginalFromDate() == null) row.setOriginalFromDate(previousFrom);
    if (row.getOriginalToDate() == null) row.setOriginalToDate(previousTo);
    row.setFromDate(from);
    row.setToDate(to);
    if (body.leaveType() != null && !body.leaveType().isBlank()) {
      row.setLeaveType(body.leaveType().trim());
    }
    if (body.reason() != null && !body.reason().isBlank()) {
      row.setReason(body.reason().trim());
    }
    rebuildDays(row);
    if ("Approved".equals(previous) || "PartiallyApproved".equals(previous)) {
      markDays(row.getId(), from, to, "Approved", "Approved");
      applyApprovedRange(row, from, to);
      markAttendance(row, "On Leave");
    }
    recordActor(row, user, remarks, row.getStatus(), previous, true);
    writeAudit(user, row, "Edited", previous, row.getStatus(), from, to, remarks + " (was " + previousFrom + " to " + previousTo + ")", true, true);
    notifyParties(user, row, "Leave dates updated", "Your leave request was corrected by HR to " + from + " - " + to + ". Reason: " + remarks, true);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView requestRevision(AuthenticatedUser user, UUID id, ReopenLeaveRequest body) {
    requireOverride(user);
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if (!"Pending".equals(row.getStatus()) && !"PartiallyApproved".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending leave can be returned for modification");
    }
    String remarks = requiredText(body == null ? null : body.remarks(), "Tell the employee what to change");
    String previous = row.getStatus();
    row.setStatus("RevisionRequested");
    recordActor(row, user, remarks, "RevisionRequested", previous, true);
    writeAudit(user, row, "RevisionRequested", previous, "RevisionRequested", row.getFromDate(), row.getToDate(), remarks, true, true);
    notifyParties(user, row, "Please modify your leave request", "HR asked you to update this leave request. Reason: " + remarks, true);
    return toView(leave.save(row), true);
  }

  @Transactional
  public LeaveView reopen(AuthenticatedUser user, UUID id, ReopenLeaveRequest body) {
    requireOverride(user);
    HrmLeaveRequest row = require(id);
    ensureDays(row);
    if ("Pending".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This request is already pending");
    }
    String remarks = requiredText(body == null ? null : body.remarks(), "A reopen reason is required");
    String previous = row.getStatus();
    if ("Approved".equals(previous) || "PartiallyApproved".equals(previous)) {
      int approvedDays = (int) days.findByRequestIdOrderByDayAsc(row.getId()).stream().filter(item -> "Approved".equals(item.getDayStatus())).count();
      creditBalance(row, approvedDays, "Reopened leave");
      clearOnLeaveAttendance(row);
    }
    setAllDays(row.getId(), "Requested");
    row.setApprovedFromDate(null);
    row.setApprovedToDate(null);
    row.setStatus("Pending");
    recordActor(row, user, remarks, "Pending", previous, true);
    writeAudit(user, row, "Reopened", previous, "Pending", row.getFromDate(), row.getToDate(), remarks, true, true);
    notifyParties(user, row, "Leave reopened", "Your leave request was returned to pending approval. Reason: " + remarks, true);
    return toView(leave.save(row), true);
  }

  public LeaveView toView(HrmLeaveRequest row, boolean includeHistory) {
    ensureDays(row);
    List<HrmLeaveDay> dayRows = days.findByRequestIdOrderByDayAsc(row.getId());
    int requested = dayRows.size();
    int approved = (int) dayRows.stream().filter(item -> "Approved".equals(item.getDayStatus())).count();
    List<LeaveAuditView> history = includeHistory
        ? audit.findByRequestIdOrderByCreatedAtAsc(row.getId()).stream().map(this::auditView).toList()
        : List.of();
    return new LeaveView(
        row.getId(),
        row.getPersonId(),
        row.getPersonName(),
        row.getLeaveType(),
        row.getFromDate(),
        row.getToDate(),
        row.getReason(),
        row.getStatus(),
        row.getApproverRemarks(),
        row.getCreatedAt(),
        row.getPublicCode(),
        row.getDepartment() == null ? departmentFor(null) : row.getDepartment(),
        row.getOriginalFromDate(),
        row.getOriginalToDate(),
        row.getApprovedFromDate(),
        row.getApprovedToDate(),
        requested,
        approved,
        row.getManagerStatus(),
        row.getManagerRemarks(),
        row.getManagerName(),
        row.isAdminOverride(),
        dayRows.stream().map(item -> new LeaveDayView(item.getDay(), item.getDayStatus())).toList(),
        history,
        row.getDuration(),
        row.getContactDetails(),
        row.getHandoverNotes());
  }

  public void ensureDays(HrmLeaveRequest row) {
    if (row.getId() == null || row.getFromDate() == null || row.getToDate() == null) return;
    if (row.getPublicCode() == null || row.getPublicCode().isBlank()) {
      row.setPublicCode(nextCode());
    }
    if (row.getDepartment() == null || row.getDepartment().isBlank()) {
      row.setDepartment("School");
    }
    if (row.getOriginalFromDate() == null) row.setOriginalFromDate(row.getFromDate());
    if (row.getOriginalToDate() == null) row.setOriginalToDate(row.getToDate());
    List<HrmLeaveDay> existing = days.findByRequestIdOrderByDayAsc(row.getId());
    if (!existing.isEmpty()) return;
    for (LocalDate day = row.getFromDate(); !day.isAfter(row.getToDate()); day = day.plusDays(1)) {
      HrmLeaveDay item = new HrmLeaveDay();
      item.setRequestId(row.getId());
      item.setPersonId(row.getPersonId());
      item.setDay(day);
      item.setDayStatus(defaultDayStatus(row.getStatus()));
      days.save(item);
    }
  }

  public String nextCode() {
    long n = leave.count() + 1001;
    while (leave.existsByPublicCode("LR-" + n)) {
      n++;
    }
    return "LR-" + n;
  }

  private static String restoreStatus(HrmLeaveRequest row) {
    if (row.getApprovedFromDate() != null
        && row.getApprovedToDate() != null
        && (!row.getApprovedFromDate().equals(row.getFromDate()) || !row.getApprovedToDate().equals(row.getToDate()))) {
      return "PartiallyApproved";
    }
    return "Approved";
  }

  public static String departmentFor(Role role) {
    if (role == Role.TEACHER) return "Teaching";
    if (role != null && role.isAdmin()) return "Administration";
    return "School";
  }

  private void rebuildDays(HrmLeaveRequest row) {
    Map<LocalDate, HrmLeaveDay> existing = new HashMap<>();
    for (HrmLeaveDay item : days.findByRequestIdOrderByDayAsc(row.getId())) {
      existing.put(item.getDay(), item);
    }
    for (LocalDate day = row.getFromDate(); !day.isAfter(row.getToDate()); day = day.plusDays(1)) {
      HrmLeaveDay item = existing.remove(day);
      if (item == null) {
        item = new HrmLeaveDay();
        item.setRequestId(row.getId());
        item.setPersonId(row.getPersonId());
        item.setDay(day);
      }
      item.setDayStatus("Requested");
      days.save(item);
    }
    if (!existing.isEmpty()) {
      days.deleteAll(existing.values());
    }
  }

  private void markDays(UUID requestId, LocalDate approvedFrom, LocalDate approvedTo, String inside, String outside) {
    for (HrmLeaveDay item : days.findByRequestIdOrderByDayAsc(requestId)) {
      boolean inRange = !item.getDay().isBefore(approvedFrom) && !item.getDay().isAfter(approvedTo);
      item.setDayStatus(inRange ? inside : outside);
      days.save(item);
    }
  }

  private void setAllDays(UUID requestId, String status) {
    for (HrmLeaveDay item : days.findByRequestIdOrderByDayAsc(requestId)) {
      item.setDayStatus(status);
      days.save(item);
    }
  }

  private void applyApprovedRange(HrmLeaveRequest row, LocalDate from, LocalDate to) {
    row.setApprovedFromDate(from);
    row.setApprovedToDate(to);
    row.setStatus(from.equals(row.getFromDate()) && to.equals(row.getToDate()) ? "Approved" : "PartiallyApproved");
  }

  private void recordActor(HrmLeaveRequest row, AuthenticatedUser user, String remarks, String status, String previous, boolean override) {
    row.setApproverRemarks(remarks);
    row.setLastActorId(user.id());
    row.setLastActorName(name(user));
    row.setAdminOverride(override || row.isAdminOverride());
    row.setUpdatedAt(Instant.now());
    if (!override && row.getManagerStatus() == null) {
      row.setManagerStatus(status);
      row.setManagerRemarks(remarks);
      row.setManagerId(user.id());
      row.setManagerName(name(user));
      row.setManagerActedAt(Instant.now());
    } else if (override && row.getManagerStatus() == null && previous != null && !"Pending".equals(previous)) {
      row.setManagerStatus(previous);
    }
  }

  private void writeAudit(
      AuthenticatedUser user,
      HrmLeaveRequest row,
      String action,
      String previous,
      String next,
      LocalDate newFrom,
      LocalDate newTo,
      String reason,
      boolean notify,
      boolean override) {
    HrmLeaveAudit item = new HrmLeaveAudit();
    item.setRequestId(row.getId());
    item.setAction(action);
    item.setActorId(user.id());
    item.setActorName(name(user));
    item.setActorRole(user.role().name());
    item.setAdminOverride(override);
    item.setPreviousStatus(previous);
    item.setNewStatus(next);
    item.setPreviousFromDate(row.getOriginalFromDate() == null ? row.getFromDate() : row.getOriginalFromDate());
    item.setPreviousToDate(row.getOriginalToDate() == null ? row.getToDate() : row.getOriginalToDate());
    item.setNewFromDate(newFrom);
    item.setNewToDate(newTo);
    item.setReason(reason);
    item.setNotifiedEmployee(notify);
    item.setNotifiedManager(notify);
    audit.save(item);
  }

  private void creditBalance(HrmLeaveRequest row, int approvedDays, String reason) {
    if (approvedDays <= 0) return;
    HrmLeaveBalanceTx tx = new HrmLeaveBalanceTx();
    tx.setPersonId(row.getPersonId());
    tx.setLeaveType(row.getLeaveType());
    tx.setYear(row.getFromDate() == null ? LocalDate.now().getYear() : row.getFromDate().getYear());
    tx.setDeltaDays(approvedDays);
    tx.setRequestId(row.getId());
    tx.setReason(reason);
    balances.save(tx);
  }

  private void markAttendance(HrmLeaveRequest row, String status) {
    for (HrmLeaveDay item : days.findByRequestIdOrderByDayAsc(row.getId())) {
      if (!"Approved".equals(item.getDayStatus())) continue;
      HrmAttendance log = attendance.findByPersonIdAndDay(row.getPersonId(), item.getDay()).orElseGet(HrmAttendance::new);
      if (log.getInTime() != null) continue;
      log.setPersonId(row.getPersonId());
      log.setDay(item.getDay());
      log.setStatus(status);
      attendance.save(log);
    }
  }

  private void clearOnLeaveAttendance(HrmLeaveRequest row) {
    for (HrmLeaveDay item : days.findByRequestIdOrderByDayAsc(row.getId())) {
      attendance.findByPersonIdAndDay(row.getPersonId(), item.getDay()).ifPresent(log -> {
        if ("On Leave".equals(log.getStatus()) && log.getInTime() == null) {
          log.setStatus("Present");
          attendance.save(log);
        }
      });
    }
  }

  private void notifyParties(AuthenticatedUser actor, HrmLeaveRequest row, String title, String body, boolean override) {
    String ref = row.getId() + ":" + Instant.now().toEpochMilli();
    notice(row.getPersonId(), "hrm.leave", ref + ":employee", title, body);
    String managerTitle = override ? title + " (HR override)" : title;
    String managerBody = override
        ? actorName(actor) + " recorded an HR override on " + code(row) + ". " + body
        : body;
    try {
      for (UserInfo admin : identity.byRole(Role.ADMIN)) {
        if (admin.id().equals(actor.id()) || admin.id().equals(row.getPersonId())) continue;
        notice(admin.id(), "hrm.leave", ref + ":manager:" + admin.id(), managerTitle, managerBody);
      }
      for (UserInfo admin : identity.byRole(Role.SUPER_ADMIN)) {
        if (admin.id().equals(actor.id()) || admin.id().equals(row.getPersonId())) continue;
        notice(admin.id(), "hrm.leave", ref + ":manager:" + admin.id(), managerTitle, managerBody);
      }
    } catch (RuntimeException ignored) {
      // Approval must still save if identity lookup is down.
    }
  }

  private void notice(UUID userId, String type, String referenceId, String title, String body) {
    HrmNotice notice = new HrmNotice();
    notice.setUserId(userId);
    notice.setType(type);
    notice.setReferenceId(referenceId);
    notice.setTitle(title);
    notice.setBody(body);
    notices.save(notice);
  }

  private LeaveAuditView auditView(HrmLeaveAudit row) {
    return new LeaveAuditView(
        row.getId(),
        row.getAction(),
        row.getActorName(),
        row.getActorRole(),
        row.isAdminOverride(),
        row.getPreviousStatus(),
        row.getNewStatus(),
        row.getPreviousFromDate(),
        row.getPreviousToDate(),
        row.getNewFromDate(),
        row.getNewToDate(),
        row.getReason(),
        row.isNotifiedEmployee(),
        row.isNotifiedManager(),
        row.getCreatedAt());
  }

  private HrmLeaveRequest require(UUID id) {
    return leave.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Leave request not found"));
  }

  private static int count(List<LeaveView> rows, String status) {
    return (int) rows.stream().filter(row -> status.equals(row.status())).count();
  }

  private static String defaultDayStatus(String status) {
    if ("Approved".equals(status)) return "Approved";
    if ("Cancelled".equals(status)) return "Cancelled";
    if ("Rejected".equals(status)) return "NotApproved";
    if ("PartiallyApproved".equals(status)) return "Requested";
    return "Requested";
  }

  private static LocalDate required(LocalDate value, String message) {
    if (value == null) throw new ApiException(HttpStatus.BAD_REQUEST, message);
    return value;
  }

  private static String requiredText(String raw, String message) {
    if (raw == null || raw.isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, message);
    return raw.trim();
  }

  private static String name(AuthenticatedUser user) {
    if (user.fullName() == null || user.fullName().isBlank()) return user.email();
    return user.fullName();
  }

  private static String actorName(AuthenticatedUser user) {
    return name(user);
  }

  private static String code(HrmLeaveRequest row) {
    return row.getPublicCode() == null ? row.getId().toString() : row.getPublicCode();
  }

  private static String fullApproveMessage(HrmLeaveRequest row, String remarks) {
    String extra = remarks == null || remarks.isBlank() ? "" : " Note: " + remarks;
    return "Your " + row.getLeaveType() + " leave from " + row.getFromDate() + " to " + row.getToDate() + " was fully approved." + extra;
  }

  private static String partialMessage(HrmLeaveRequest row, LocalDate from, LocalDate to, String remarks) {
    return "Your "
        + row.getLeaveType()
        + " leave was partially approved. Approved: "
        + from
        + " to "
        + to
        + ". Remaining dates in "
        + row.getFromDate()
        + " to "
        + row.getToDate()
        + " are not approved. Reason: "
        + remarks;
  }

  static int requestedDays(LocalDate from, LocalDate to) {
    if (from == null || to == null) return 0;
    return (int) ChronoUnit.DAYS.between(from, to) + 1;
  }
}
