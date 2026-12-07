package com.fairyland.academic.web;

import com.fairyland.academic.dto.SchoolStudentDtos.ActivityItem;
import com.fairyland.academic.dto.SchoolStudentDtos.CalendarItem;
import com.fairyland.academic.dto.SchoolStudentDtos.LeaveRequest;
import com.fairyland.academic.dto.SchoolStudentDtos.LeaveRow;
import com.fairyland.academic.dto.SchoolStudentDtos.NoticeItem;
import com.fairyland.academic.dto.SchoolStudentDtos.PortalView;
import com.fairyland.academic.service.SchoolStudentNoticeService;
import com.fairyland.academic.service.SchoolStudentPortalService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/student")
public class SchoolStudentPortalController {
  private final SchoolStudentPortalService portal;
  private final SchoolStudentNoticeService notices;

  public SchoolStudentPortalController(SchoolStudentPortalService portal, SchoolStudentNoticeService notices) {
    this.portal = portal;
    this.notices = notices;
  }

  @GetMapping("/portal")
  public PortalView portal(HttpServletRequest request) {
    return portal.portal(CurrentUsers.require(request));
  }

  @GetMapping("/activities")
  public List<ActivityItem> activities(
      @RequestParam(required = false) String category,
      @RequestParam(required = false) String status,
      HttpServletRequest request) {
    return portal.activities(CurrentUsers.require(request), category, status);
  }

  @GetMapping("/calendar")
  public List<CalendarItem> calendar(HttpServletRequest request) {
    return portal.calendar(CurrentUsers.require(request));
  }

  @GetMapping("/notifications")
  public List<NoticeItem> notifications(HttpServletRequest request) {
    return notices.list(CurrentUsers.require(request));
  }

  @PostMapping("/notifications/{id}/read")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void read(@PathVariable UUID id, HttpServletRequest request) {
    notices.markRead(CurrentUsers.require(request), id);
  }

  @PostMapping("/notifications/read-all")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void readAll(HttpServletRequest request) {
    notices.markAllRead(CurrentUsers.require(request));
  }

  @DeleteMapping("/notifications/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void archive(@PathVariable UUID id, HttpServletRequest request) {
    notices.archive(CurrentUsers.require(request), id);
  }

  @GetMapping("/leave")
  public List<LeaveRow> leave(HttpServletRequest request) {
    return notices.leaveList(CurrentUsers.require(request));
  }

  @PostMapping("/leave")
  public LeaveRow applyLeave(@RequestBody LeaveRequest body, HttpServletRequest request) {
    return notices.applyLeave(CurrentUsers.require(request), body);
  }
}
