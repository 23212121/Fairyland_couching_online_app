package com.fairyland.academic.web;

import com.fairyland.academic.dto.HrmDtos.AnnouncementRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementView;
import com.fairyland.academic.dto.HrmDtos.ApproverView;
import com.fairyland.academic.dto.HrmDtos.AttendanceSiteView;
import com.fairyland.academic.dto.HrmDtos.AttendanceView;
import com.fairyland.academic.dto.HrmDtos.CampusSiteRequest;
import com.fairyland.academic.dto.HrmDtos.CampusSiteView;
import com.fairyland.academic.dto.HrmDtos.ClockInRequest;
import com.fairyland.academic.dto.HrmDtos.ClockOutRequest;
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
import com.fairyland.academic.dto.HrmDtos.AdminOverview;
import com.fairyland.academic.dto.HrmDtos.AttendanceCorrectionRequest;
import com.fairyland.academic.dto.HrmDtos.AttendanceCorrectionView;
import com.fairyland.academic.dto.HrmDtos.CorrectionDecisionRequest;
import com.fairyland.academic.dto.HrmDtos.DailyAttendanceBoard;
import com.fairyland.academic.dto.HrmDtos.LeaveCalendarBoard;
import com.fairyland.academic.dto.HrmDtos.MonthlyRegister;
import com.fairyland.academic.service.HrmAdminService;
import com.fairyland.academic.service.HrmLeaveAdminService;
import com.fairyland.academic.service.HrmService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import java.time.LocalDate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/hrm")
public class HrmController {
  private final HrmService hrm;
  private final HrmLeaveAdminService leaveAdminService;
  private final HrmAdminService adminService;

  @Autowired
  public HrmController(HrmService hrm, HrmLeaveAdminService leaveAdminService, HrmAdminService adminService) {
    this.hrm = hrm;
    this.leaveAdminService = leaveAdminService;
    this.adminService = adminService;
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

  @GetMapping("/site")
  public CampusSiteView campusSite(HttpServletRequest request) {
    return hrm.campusSite(CurrentUsers.require(request));
  }

  @PostMapping("/site")
  public CampusSiteView saveCampusSite(@RequestBody CampusSiteRequest body, HttpServletRequest request) {
    return hrm.saveCampusSite(CurrentUsers.require(request), body);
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
  public AttendanceView clockOut(@RequestBody(required = false) ClockOutRequest body, HttpServletRequest request) {
    return hrm.clockOut(CurrentUsers.require(request), body);
  }

  @PostMapping("/attendance/mark-present")
  public AttendanceView markPresent(@RequestBody com.fairyland.academic.dto.HrmDtos.AttendanceDayRequest body, HttpServletRequest request) {
    return hrm.markPresent(CurrentUsers.require(request), body.day());
  }

  @PostMapping("/attendance/adjust")
  public AttendanceView adjustLogs(
      @RequestBody com.fairyland.academic.dto.HrmDtos.AttendanceAdjustRequest body, HttpServletRequest request) {
    return hrm.adjustLogs(CurrentUsers.require(request), body);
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

  @PostMapping("/leave-admin/{id}/revise")
  public LeaveView leaveAdminRevise(@PathVariable UUID id, @RequestBody ReopenLeaveRequest body, HttpServletRequest request) {
    return leaveAdminService.requestRevision(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/admin/overview")
  public AdminOverview adminOverview(HttpServletRequest request) {
    return adminService.overview(CurrentUsers.require(request));
  }

  @GetMapping("/admin/attendance")
  public DailyAttendanceBoard adminDaily(
      @RequestParam(required = false) LocalDate day, HttpServletRequest request) {
    return adminService.daily(CurrentUsers.require(request), day);
  }

  @GetMapping("/admin/attendance/month")
  public MonthlyRegister adminMonth(
      @RequestParam int year, @RequestParam int month, HttpServletRequest request) {
    return adminService.monthly(CurrentUsers.require(request), year, month);
  }

  @GetMapping("/admin/leave-calendar")
  public LeaveCalendarBoard adminLeaveCalendar(
      @RequestParam int year, @RequestParam int month, HttpServletRequest request) {
    return adminService.calendar(CurrentUsers.require(request), year, month);
  }

  @GetMapping("/admin/corrections")
  public List<AttendanceCorrectionView> adminCorrections(HttpServletRequest request) {
    return adminService.corrections(CurrentUsers.require(request));
  }

  @GetMapping("/attendance/corrections")
  public List<AttendanceCorrectionView> myCorrections(HttpServletRequest request) {
    return adminService.myCorrections(CurrentUsers.require(request));
  }

  @PostMapping("/attendance/correction")
  public AttendanceCorrectionView requestCorrection(
      @RequestBody AttendanceCorrectionRequest body, HttpServletRequest request) {
    return adminService.requestCorrection(CurrentUsers.require(request), body);
  }

  @PostMapping("/admin/corrections/{id}/decision")
  public AttendanceCorrectionView decideCorrection(
      @PathVariable UUID id, @RequestBody CorrectionDecisionRequest body, HttpServletRequest request) {
    return adminService.decideCorrection(CurrentUsers.require(request), id, body);
  }
}
