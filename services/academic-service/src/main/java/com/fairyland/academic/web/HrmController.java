package com.fairyland.academic.web;

import com.fairyland.academic.dto.HrmDtos.AnnouncementRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementView;
import com.fairyland.academic.dto.HrmDtos.ApproverView;
import com.fairyland.academic.dto.HrmDtos.AttendanceView;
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
import com.fairyland.academic.dto.HrmDtos.PolicyRequest;
import com.fairyland.academic.dto.HrmDtos.PolicyView;
import com.fairyland.academic.dto.HrmDtos.PostRequest;
import com.fairyland.academic.dto.HrmDtos.PostView;
import com.fairyland.academic.dto.HrmDtos.ReviewRequest;
import com.fairyland.academic.dto.HrmDtos.ReviewView;
import com.fairyland.academic.dto.HrmDtos.WfhRequest;
import com.fairyland.academic.dto.HrmDtos.WfhView;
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

  @Autowired
  public HrmController(HrmService hrm) {
    this.hrm = hrm;
  }

  @GetMapping
  public HomeView home(HttpServletRequest request) {
    return hrm.home(CurrentUsers.require(request));
  }

  @GetMapping("/attendance")
  public BoardView attendance(HttpServletRequest request) {
    return hrm.board(CurrentUsers.require(request));
  }

  @PostMapping("/attendance/in")
  public AttendanceView clockIn(HttpServletRequest request) {
    return hrm.clockIn(CurrentUsers.require(request));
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

  @PostMapping("/leave/{id}/decision")
  public LeaveView decideLeave(@PathVariable UUID id, @RequestBody DecisionRequest body, HttpServletRequest request) {
    return hrm.decideLeave(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/wfh/{id}/decision")
  public WfhView decideWfh(@PathVariable UUID id, @RequestBody DecisionRequest body, HttpServletRequest request) {
    return hrm.decideWfh(CurrentUsers.require(request), id, body);
  }
}
