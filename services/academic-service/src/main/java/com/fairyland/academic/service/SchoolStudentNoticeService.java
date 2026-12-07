package com.fairyland.academic.service;

import com.fairyland.academic.domain.SchoolStudentNotice;
import com.fairyland.academic.dto.SchoolStudentDtos.LeaveRequest;
import com.fairyland.academic.dto.SchoolStudentDtos.LeaveRow;
import com.fairyland.academic.dto.SchoolStudentDtos.NoticeItem;
import com.fairyland.academic.repo.SchoolStudentLeaveRepository;
import com.fairyland.academic.repo.SchoolStudentNoticeRepository;
import com.fairyland.academic.domain.SchoolStudentLeave;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SchoolStudentNoticeService {
  private final SchoolStudentNoticeRepository notices;
  private final SchoolStudentLeaveRepository leave;

  public SchoolStudentNoticeService(
      SchoolStudentNoticeRepository notices, SchoolStudentLeaveRepository leave) {
    this.notices = notices;
    this.leave = leave;
  }

  public void notifyStudent(
      UUID studentId, String category, String title, String body, String link, String referenceId) {
    if (studentId == null || title == null || title.isBlank()) {
      return;
    }
    String ref = referenceId == null || referenceId.isBlank() ? UUID.randomUUID().toString() : referenceId;
    if (notices.findByStudentUserIdAndCategoryAndReferenceId(studentId, category, ref).isPresent()) {
      return;
    }
    SchoolStudentNotice row = new SchoolStudentNotice();
    row.setStudentUserId(studentId);
    row.setCategory(category);
    row.setTitle(title.trim());
    row.setBody(body == null || body.isBlank() ? title.trim() : body.trim());
    row.setLink(link);
    row.setReferenceId(ref);
    row.setRead(false);
    row.setArchived(false);
    notices.save(row);
  }

  public List<NoticeItem> list(AuthenticatedUser user) {
    AccessGuard.requireSchoolStudent(user);
    return notices.findByStudentUserIdAndArchivedFalseOrderByCreatedAtDesc(user.id()).stream()
        .map(SchoolStudentNoticeService::toNotice)
        .toList();
  }

  public long unread(UUID studentId) {
    return notices.countByStudentUserIdAndReadFalseAndArchivedFalse(studentId);
  }

  @Transactional
  public void markRead(AuthenticatedUser user, UUID id) {
    AccessGuard.requireSchoolStudent(user);
    SchoolStudentNotice row = notices.findByIdAndStudentUserId(id, user.id())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Notification not found"));
    row.setRead(true);
  }

  @Transactional
  public void markAllRead(AuthenticatedUser user) {
    AccessGuard.requireSchoolStudent(user);
    for (SchoolStudentNotice row : notices.findByStudentUserIdAndReadFalseAndArchivedFalse(user.id())) {
      row.setRead(true);
    }
  }

  @Transactional
  public void archive(AuthenticatedUser user, UUID id) {
    AccessGuard.requireSchoolStudent(user);
    SchoolStudentNotice row = notices.findByIdAndStudentUserId(id, user.id())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Notification not found"));
    row.setArchived(true);
    row.setRead(true);
  }

  public List<LeaveRow> leaveList(AuthenticatedUser user) {
    AccessGuard.requireSchoolStudent(user);
    return leave.findByStudentUserIdOrderByFromDateDesc(user.id()).stream()
        .map(SchoolStudentNoticeService::toLeave)
        .toList();
  }

  @Transactional
  public LeaveRow applyLeave(AuthenticatedUser user, LeaveRequest request) {
    AccessGuard.requireSchoolStudent(user);
    if (request.fromDate() == null || request.toDate() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose leave dates");
    }
    if (request.toDate().isBefore(request.fromDate())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Leave end cannot be before the start");
    }
    String type = request.leaveType() == null || request.leaveType().isBlank() ? "CASUAL" : request.leaveType().trim();
    SchoolStudentLeave row = new SchoolStudentLeave();
    row.setStudentUserId(user.id());
    row.setLeaveType(type);
    row.setFromDate(request.fromDate());
    row.setToDate(request.toDate());
    row.setReason(request.reason() == null ? "" : request.reason().trim());
    row.setStatus("PENDING");
    SchoolStudentLeave saved = leave.save(row);
    notifyStudent(
        user.id(),
        "ATTENDANCE",
        "Leave request submitted",
        "Your " + type.toLowerCase() + " leave from " + request.fromDate() + " is pending approval.",
        "/school/student/attendance",
        saved.getId().toString());
    return toLeave(saved);
  }

  public void notifyLeaveDecision(UUID studentId, SchoolStudentLeave row) {
    boolean approved = "APPROVED".equalsIgnoreCase(row.getStatus());
    notifyStudent(
        studentId,
        "ATTENDANCE",
        approved ? "Leave request approved" : "Leave request " + row.getStatus().toLowerCase(),
        "Your leave from " + row.getFromDate() + " to " + row.getToDate() + " was " + row.getStatus().toLowerCase() + ".",
        "/school/student/attendance",
        row.getId() + "-" + row.getStatus());
  }

  private static NoticeItem toNotice(SchoolStudentNotice row) {
    return new NoticeItem(
        row.getId(),
        row.getCategory(),
        row.getTitle(),
        row.getBody(),
        row.getLink(),
        row.isRead(),
        row.isArchived(),
        row.getCreatedAt());
  }

  private static LeaveRow toLeave(SchoolStudentLeave row) {
    return new LeaveRow(
        row.getId(),
        row.getLeaveType(),
        row.getFromDate(),
        row.getToDate(),
        row.getReason(),
        row.getStatus(),
        row.getCreatedAt());
  }

  public static String activityStatusForLeave(String status) {
    if ("APPROVED".equalsIgnoreCase(status) || "REJECTED".equalsIgnoreCase(status)) {
      return "COMPLETED";
    }
    return "PENDING";
  }

  public static boolean isOverdue(LocalDate due) {
    return due != null && due.isBefore(LocalDate.now());
  }
}
