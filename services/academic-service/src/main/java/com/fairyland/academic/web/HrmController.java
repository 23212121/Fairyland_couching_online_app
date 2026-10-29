package com.fairyland.academic.web;

import com.fairyland.academic.dto.HrmDtos.AnnouncementRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementView;
import com.fairyland.academic.dto.HrmDtos.ApproverView;
import com.fairyland.academic.dto.HrmDtos.AttendanceSiteView;
import com.fairyland.academic.dto.HrmDtos.AttendanceView;
import com.fairyland.academic.dto.HrmDtos.ClockInRequest;
import com.fairyland.academic.dto.HrmDtos.WifiHandshakeRequest;
import com.fairyland.academic.dto.HrmDtos.WifiHandshakeResponse;
import com.fairyland.academic.dto.HrmDtos.BoardView;
import com.fairyland.academic.dto.HrmDtos.DecisionRequest;
import com.fairyland.academic.dto.HrmDtos.HolidayRequest;
import com.fairyland.academic.dto.HrmDtos.HolidayView;
import com.fairyland.academic.dto.HrmDtos.HomeView;
import com.fairyland.academic.dto.HrmDtos.InboxView;
import com.fairyland.academic.dto.HrmDtos.LeaveBoard;
import com.fairyland.academic.dto.HrmDtos.LeaveRequest;
import com.fairyland.academic.dto.HrmDtos.LeaveView;
import com.fairyland.academic.dto.HrmDtos.ManageView;
import com.fairyland.academic.dto.HrmDtos.ObjectiveProgressRequest;
import com.fairyland.academic.dto.HrmDtos.ObjectiveRequest;
import com.fairyland.academic.dto.HrmDtos.ObjectiveView;
import com.fairyland.academic.dto.HrmDtos.ObjectivesBoardView;
import com.fairyland.academic.dto.HrmDtos.PolicyRequest;
import com.fairyland.academic.dto.HrmDtos.PolicyView;
import com.fairyland.academic.dto.HrmDtos.PostRequest;
import com.fairyland.academic.dto.HrmDtos.PostView;
import com.fairyland.academic.dto.HrmDtos.ReviewRequest;
import com.fairyland.academic.dto.HrmDtos.ReviewView;
import com.fairyland.academic.dto.HrmDtos.WfhRequest;
import com.fairyland.academic.dto.HrmDtos.WfhView;
import com.fairyland.academic.dto.HrmDtos.CancelApprovedLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.EditLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.LeaveAdminBoard;
import com.fairyland.academic.dto.HrmDtos.PartialApproveRequest;
import com.fairyland.academic.dto.HrmDtos.RejectLeaveRequest;
import com.fairyland.academic.dto.HrmDtos.ReopenLeaveRequest;
import com.fairyland.academic.service.HrmLeaveAdminService;
import com.fairyland.academic.service.HrmService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/hrm")
public class HrmController {
  private final HrmService hrm;
  private final HrmLeaveAdminService leaveAdminService;

  @Autowired
  public HrmController(HrmService hrm, HrmLeaveAdminService leaveAdminService) {
    this.hrm = hrm;
    this.leaveAdminService = leaveAdminService;
  }

  @GetMapping
  public HomeView home(HttpServletRequest request) {
    return hrm.home(CurrentUsers.require(request));
  }

  @GetMapping("/attendance")
  public BoardView attendance(HttpServletRequest request) {
    return hrm.board(CurrentUsers.require(request));
  }

  @GetMapping("/attendance/site")
  public AttendanceSiteView attendanceSite(HttpServletRequest request) {
    return hrm.attendanceSite(CurrentUsers.require(request));
  }

  @PostMapping("/attendance/wifi-handshake")
  public WifiHandshakeResponse wifiHandshake(@RequestBody WifiHandshakeRequest body, HttpServletRequest request) {
    return hrm.wifiHandshake(CurrentUsers.require(request), body, request);
  }

  @PostMapping("/attendance/in")
  public AttendanceView clockIn(@RequestBody(required = false) ClockInRequest body, HttpServletRequest request) {
    return hrm.clockIn(CurrentUsers.require(request), body);
  }

  @PostMapping("/attendance/out")
  public AttendanceView clockOut(HttpServletRequest request) {
    return hrm.clockOut(CurrentUsers.require(request));
  }

  @PostMapping("/wfh")
  public WfhView wfh(@RequestBody WfhRequest body, HttpServletRequest request) {
    return hrm.requestWfh(CurrentUsers.require(request), body);
  }

  @GetMapping("/leave")
  public LeaveBoard leave(HttpServletRequest request) {
    return hrm.leaveBoard(CurrentUsers.require(request));
  }

  @PostMapping("/leave")
  public LeaveView leave(@RequestBody LeaveRequest body, HttpServletRequest request) {
    return hrm.requestLeave(CurrentUsers.require(request), body);
  }

  @GetMapping("/holidays")
  public List<HolidayView> holidays(HttpServletRequest request) {
    return hrm.holidayList(CurrentUsers.require(request));
  }

  @PostMapping("/holidays")
  public HolidayView holiday(@RequestBody HolidayRequest body, HttpServletRequest request) {
    return hrm.addHoliday(CurrentUsers.require(request), body);
  }

  @PostMapping("/posts")
  public PostView post(@RequestBody PostRequest body, HttpServletRequest request) {
    return hrm.addPost(CurrentUsers.require(request), body);
  }

  @GetMapping("/reviews")
  public List<ReviewView> reviews(HttpServletRequest request) {
    return hrm.reviewList(CurrentUsers.require(request));
  }

  @PostMapping("/reviews")
  public ReviewView review(@RequestBody ReviewRequest body, HttpServletRequest request) {
    return hrm.addReview(CurrentUsers.require(request), body);
  }

  @GetMapping("/objectives")
  public ObjectivesBoardView objectives(HttpServletRequest request) {
    return hrm.objectivesBoard(CurrentUsers.require(request));
  }

  @PostMapping("/objectives")
  public ObjectiveView objective(@RequestBody ObjectiveRequest body, HttpServletRequest request) {
    return hrm.addObjective(CurrentUsers.require(request), body);
  }

  @PostMapping("/objectives/{id}/progress")
  public ObjectiveView objectiveProgress(
      @PathVariable UUID id,
      @RequestBody ObjectiveProgressRequest body,
      HttpServletRequest request) {
    int progress = body.progressPercent() == null ? 0 : body.progressPercent();
    return hrm.updateObjectiveProgress(CurrentUsers.require(request), id, progress);
  }

  @GetMapping("/inbox")
  public InboxView inbox(HttpServletRequest request) {
    return hrm.inbox(CurrentUsers.require(request));
  }

  @GetMapping("/approvals")
  public ApproverView approvals(HttpServletRequest request) {
    return hrm.approvals(CurrentUsers.require(request));
  }

  @GetMapping("/manage")
  public ManageView manage(HttpServletRequest request) {
    return hrm.manage(CurrentUsers.require(request));
  }

  @PostMapping("/leave-types")
  public PolicyView leaveType(@RequestBody PolicyRequest body, HttpServletRequest request) {
    return hrm.savePolicy(CurrentUsers.require(request), body);
  }

  @PostMapping("/announcements")
  public AnnouncementView announcement(@RequestBody AnnouncementRequest body, HttpServletRequest request) {
    return hrm.addAnnouncement(CurrentUsers.require(request), body);
  }

  @PostMapping("/leave/{id}/cancel")
  public LeaveView cancelLeave(@PathVariable UUID id, HttpServletRequest request) {
    return hrm.cancelLeave(CurrentUsers.require(request), id);
  }

  @PostMapping("/leave/{id}/decision")
  public LeaveView decideLeave(@PathVariable UUID id, @RequestBody DecisionRequest body, HttpServletRequest request) {
    return hrm.decideLeave(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/wfh/{id}/decision")
  public WfhView decideWfh(@PathVariable UUID id, @RequestBody DecisionRequest body, HttpServletRequest request) {
    return hrm.decideWfh(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/leave-admin")
  public LeaveAdminBoard leaveAdmin(HttpServletRequest request) {
    return leaveAdminService.board(CurrentUsers.require(request));
  }

  @GetMapping("/leave-admin/{id}")
  public LeaveView leaveAdminDetail(@PathVariable UUID id, HttpServletRequest request) {
    return leaveAdminService.detail(CurrentUsers.require(request), id);
  }

  @PostMapping("/leave-admin/{id}/approve")
  public LeaveView leaveAdminApprove(@PathVariable UUID id, @RequestBody(required = false) DecisionRequest body, HttpServletRequest request) {
    return leaveAdminService.approve(CurrentUsers.require(request), id, body == null ? null : body.remarks());
  }

  @PostMapping("/leave-admin/{id}/partial")
  public LeaveView leaveAdminPartial(@PathVariable UUID id, @RequestBody PartialApproveRequest body, HttpServletRequest request) {
    return leaveAdminService.partial(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/leave-admin/{id}/reject")
  public LeaveView leaveAdminReject(@PathVariable UUID id, @RequestBody RejectLeaveRequest body, HttpServletRequest request) {
    return leaveAdminService.reject(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/leave-admin/{id}/cancel")
  public LeaveView leaveAdminCancel(@PathVariable UUID id, @RequestBody CancelApprovedLeaveRequest body, HttpServletRequest request) {
    return leaveAdminService.cancelApproved(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/leave-admin/{id}/edit")
  public LeaveView leaveAdminEdit(@PathVariable UUID id, @RequestBody EditLeaveRequest body, HttpServletRequest request) {
    return leaveAdminService.edit(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/leave-admin/{id}/reopen")
  public LeaveView leaveAdminReopen(@PathVariable UUID id, @RequestBody ReopenLeaveRequest body, HttpServletRequest request) {
    return leaveAdminService.reopen(CurrentUsers.require(request), id, body);
  }
}
