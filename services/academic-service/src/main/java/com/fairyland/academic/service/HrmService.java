package com.fairyland.academic.service;

import com.fairyland.academic.domain.HrmAnnouncement;
import com.fairyland.academic.domain.HrmAttendance;
import com.fairyland.academic.domain.HrmHoliday;
import com.fairyland.academic.domain.HrmLeavePolicy;
import com.fairyland.academic.domain.HrmLeaveRequest;
import com.fairyland.academic.domain.HrmPost;
import com.fairyland.academic.domain.HrmReview;
import com.fairyland.academic.domain.HrmWfhRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementView;
import com.fairyland.academic.dto.HrmDtos.ApproverView;
import com.fairyland.academic.dto.HrmDtos.AttendanceView;
import com.fairyland.academic.dto.HrmDtos.BalanceView;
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
import com.fairyland.academic.repo.HrmAnnouncementRepository;
import com.fairyland.academic.repo.HrmAttendanceRepository;
import com.fairyland.academic.repo.HrmHolidayRepository;
import com.fairyland.academic.repo.HrmLeavePolicyRepository;
import com.fairyland.academic.repo.HrmLeaveRepository;
import com.fairyland.academic.repo.HrmPostRepository;
import com.fairyland.academic.repo.HrmReviewRepository;
import com.fairyland.academic.repo.HrmWfhRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class HrmService {
  private static final List<PolicySeed> SEEDS = List.of(
      new PolicySeed("Casual", 12),
      new PolicySeed("Sick", 8),
      new PolicySeed("Earned", 15),
      new PolicySeed("Compensatory", 6),
      new PolicySeed("Paternity", 15),
      new PolicySeed("Maternity", 90));

  private final HrmAttendanceRepository attendance;
  private final HrmLeaveRepository leave;
  private final HrmWfhRepository wfh;
  private final HrmHolidayRepository holidays;
  private final HrmPostRepository posts;
  private final HrmReviewRepository reviews;
  private final HrmLeavePolicyRepository policies;
  private final HrmAnnouncementRepository announcements;

  @Autowired
  public HrmService(
      HrmAttendanceRepository attendance,
      HrmLeaveRepository leave,
      HrmWfhRepository wfh,
      HrmHolidayRepository holidays,
      HrmPostRepository posts,
      HrmReviewRepository reviews,
      HrmLeavePolicyRepository policies,
      HrmAnnouncementRepository announcements) {
    this.attendance = attendance;
    this.leave = leave;
    this.wfh = wfh;
    this.holidays = holidays;
    this.posts = posts;
    this.reviews = reviews;
    this.policies = policies;
    this.announcements = announcements;
  }

  public HomeView home(AuthenticatedUser user) {
    staff(user);
    LocalDate today = LocalDate.now();
    HrmAttendance row = attendance.findByPersonIdAndDay(user.id(), today).orElse(null);
    List<LeaveView> pendingLeave = mine(user).stream().filter(item -> "Pending".equals(item.getStatus())).map(this::leaveView).toList();
    return new HomeView(
        name(user),
        user.role().isAdmin(),
        today,
        row == null ? null : row.getInTime(),
        row == null ? null : row.getOutTime(),
        pendingLeave.size() + pendingWfh(user).size(),
        balances(user),
        holidays.findAllByOrderByHolidayDateAsc().stream().map(this::holidayView).toList(),
        posts.findTop30ByOrderByCreatedAtDesc().stream().map(this::postView).toList(),
        announcementList());
  }

  public BoardView board(AuthenticatedUser user) {
    staff(user);
    HrmAttendance today = attendance.findByPersonIdAndDay(user.id(), LocalDate.now()).orElse(null);
    return new BoardView(
        name(user),
        today == null ? null : today.getInTime(),
        today == null ? null : today.getOutTime(),
        attendance.findByPersonIdOrderByDayDesc(user.id()).stream().map(this::attendanceView).toList(),
        wfh.findByPersonIdOrderByCreatedAtDesc(user.id()).stream().map(this::wfhView).toList());
  }

  @Transactional
  public AttendanceView clockIn(AuthenticatedUser user) {
    staff(user);
    HrmAttendance row = today(user);
    if (row.getInTime() != null) {
      throw new ApiException(HttpStatus.CONFLICT, "Already clocked in");
    }
    row.setInTime(LocalTime.now().withNano(0));
    row.setStatus("Present");
    return attendanceView(attendance.save(row));
  }

  @Transactional
  public AttendanceView clockOut(AuthenticatedUser user) {
    staff(user);
    HrmAttendance row = attendance.findByPersonIdAndDay(user.id(), LocalDate.now())
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Clock in first"));
    if (row.getInTime() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Clock in first");
    }
    if (row.getOutTime() != null) {
      throw new ApiException(HttpStatus.CONFLICT, "Already clocked out");
    }
    row.setOutTime(LocalTime.now().withNano(0));
    return attendanceView(attendance.save(row));
  }

  public LeaveBoard leaveBoard(AuthenticatedUser user) {
    staff(user);
    List<HrmLeaveRequest> rows = mine(user);
    return new LeaveBoard(
        balances(user),
        rows.stream().filter(row -> "Pending".equals(row.getStatus())).map(this::leaveView).toList(),
        rows.stream().filter(row -> !"Pending".equals(row.getStatus())).map(this::leaveView).toList());
  }

  @Transactional
  public LeaveView requestLeave(AuthenticatedUser user, LeaveRequest body) {
    staff(user);
    String type = leaveType(body.leaveType());
    LocalDate from = requiredDate(body.fromDate(), "From date is required");
    LocalDate to = requiredDate(body.toDate(), "To date is required");
    if (to.isBefore(from)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "To date must be on or after From date");
    }
    int days = (int) ChronoUnit.DAYS.between(from, to) + 1;
    BalanceView balance = balances(user).stream().filter(item -> item.leaveType().equals(type)).findFirst().orElseThrow();
    if (days > balance.available()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only " + balance.available() + " " + type + " days are available");
    }
    HrmLeaveRequest row = new HrmLeaveRequest();
    row.setPersonId(user.id());
    row.setPersonName(name(user));
    row.setLeaveType(type);
    row.setFromDate(from);
    row.setToDate(to);
    row.setReason(clean(body.reason(), 500));
    row.setStatus("Pending");
    return leaveView(leave.save(row));
  }

  @Transactional
  public WfhView requestWfh(AuthenticatedUser user, WfhRequest body) {
    staff(user);
    LocalDate from = requiredDate(body.fromDate(), "From date is required");
    LocalDate to = requiredDate(body.toDate(), "To date is required");
    if (to.isBefore(from)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "To date must be on or after From date");
    }
    HrmWfhRequest row = new HrmWfhRequest();
    row.setPersonId(user.id());
    row.setPersonName(name(user));
    row.setFromDate(from);
    row.setToDate(to);
    row.setNote(clean(body.note(), 500));
    row.setNotifyTo(clean(body.notifyTo(), 160));
    row.setStatus("Pending");
    return wfhView(wfh.save(row));
  }

  public List<HolidayView> holidayList(AuthenticatedUser user) {
    staff(user);
    return holidays.findAllByOrderByHolidayDateAsc().stream().map(this::holidayView).toList();
  }

  @Transactional
  public HolidayView addHoliday(AuthenticatedUser user, HolidayRequest body) {
    AccessGuard.requireAdmin(user);
    LocalDate date = requiredDate(body.holidayDate(), "Date is required");
    String reason = clean(body.reason(), 200);
    if (reason == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Date and reason are required");
    }
    HrmHoliday row = new HrmHoliday();
    row.setHolidayDate(date);
    row.setReason(reason);
    return holidayView(holidays.save(row));
  }

  @Transactional
  public PostView addPost(AuthenticatedUser user, PostRequest body) {
    staff(user);
    String text = clean(body.body(), 1000);
    if (text == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Write a post");
    }
    HrmPost row = new HrmPost();
    row.setPersonId(user.id());
    row.setAuthorName(name(user));
    row.setBody(text);
    return postView(posts.save(row));
  }

  public List<ReviewView> reviewList(AuthenticatedUser user) {
    staff(user);
    return reviews.findByPersonIdOrderByReviewDateDesc(user.id()).stream().map(this::reviewView).toList();
  }

  @Transactional
  public ReviewView addReview(AuthenticatedUser user, ReviewRequest body) {
    staff(user);
    if (body.rating() == null || body.rating() < 1 || body.rating() > 5) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Rating must be from 1 to 5");
    }
    LocalDate date = requiredDate(body.reviewDate(), "Review date is required");
    HrmReview row = new HrmReview();
    row.setPersonId(user.id());
    row.setReviewDate(date);
    row.setRating(body.rating());
    row.setStrengths(clean(body.strengths(), 500));
    row.setImprovements(clean(body.improvements(), 500));
    row.setManagerRemarks(clean(body.managerRemarks(), 500));
    return reviewView(reviews.save(row));
  }

  public InboxView inbox(AuthenticatedUser user) {
    staff(user);
    return new InboxView(
        pendingCount(user),
        mine(user).stream().filter(row -> "Pending".equals(row.getStatus())).map(this::leaveView).toList(),
        reviewList(user),
        pendingWfh(user).stream().map(this::wfhView).toList(),
        List.of());
  }

  public ApproverView approvals(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return new ApproverView(
        leave.findByStatusOrderByCreatedAtDesc("Pending").stream().map(this::leaveView).toList(),
        wfh.findByStatusOrderByCreatedAtDesc("Pending").stream().map(this::wfhView).toList());
  }

  @Transactional
  public LeaveView decideLeave(AuthenticatedUser user, UUID id, DecisionRequest body) {
    AccessGuard.requireAdmin(user);
    HrmLeaveRequest row = leave.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Leave request not found"));
    row.setStatus(decision(body.status()));
    row.setApproverRemarks(clean(body.remarks(), 500));
    return leaveView(leave.save(row));
  }

  @Transactional
  public WfhView decideWfh(AuthenticatedUser user, UUID id, DecisionRequest body) {
    AccessGuard.requireAdmin(user);
    HrmWfhRequest row = wfh.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Work from home request not found"));
    row.setStatus(decision(body.status()));
    row.setApproverRemarks(clean(body.remarks(), 500));
    return wfhView(wfh.save(row));
  }

  public ManageView manage(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return new ManageView(
        policyRows().stream().map(this::policyView).toList(),
        announcementList(),
        leave.findAllByOrderByCreatedAtDesc().stream().map(this::leaveView).toList());
  }

  @Transactional
  public PolicyView savePolicy(AuthenticatedUser user, PolicyRequest body) {
    AccessGuard.requireAdmin(user);
    String name = policyName(body.name());
    if (body.days() == null || body.days() < 1 || body.days() > 366) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the number of leave days");
    }
    policyRows();
    HrmLeavePolicy row = policies.findByNameIgnoreCase(name).orElseGet(HrmLeavePolicy::new);
    if (row.getId() == null) {
      int next = policyRows().stream().mapToInt(HrmLeavePolicy::getSortOrder).max().orElse(0) + 10;
      row.setSortOrder(next);
    }
    row.setName(name);
    row.setDays(body.days());
    return policyView(policies.save(row));
  }

  @Transactional
  public AnnouncementView addAnnouncement(AuthenticatedUser user, AnnouncementRequest body) {
    AccessGuard.requireAdmin(user);
    String title = clean(body.title(), 160);
    String text = clean(body.body(), 1000);
    if (title == null || text == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Announcement title and message are required");
    }
    HrmAnnouncement row = new HrmAnnouncement();
    row.setTitle(title);
    row.setBody(text);
    row.setAuthorName(name(user));
    return announcementView(announcements.save(row));
  }

  private List<BalanceView> balances(AuthenticatedUser user) {
    int year = LocalDate.now().getYear();
    List<HrmLeaveRequest> counted = mine(user).stream()
        .filter(row -> "Approved".equals(row.getStatus()) || "Pending".equals(row.getStatus()))
        .toList();
    return policyRows().stream().map(policy -> {
      int used = counted.stream()
          .filter(row -> policy.getName().equals(row.getLeaveType()) && row.getFromDate() != null && row.getFromDate().getYear() == year)
          .mapToInt(row -> (int) ChronoUnit.DAYS.between(row.getFromDate(), row.getToDate()) + 1)
          .sum();
      int quota = policy.getDays();
      return new BalanceView(policy.getName(), quota, used, Math.max(0, quota - used));
    }).toList();
  }

  private List<HrmLeavePolicy> policyRows() {
    if (policies.count() == 0) {
      int order = 10;
      for (PolicySeed seed : SEEDS) {
        HrmLeavePolicy row = new HrmLeavePolicy();
        row.setName(seed.name());
        row.setDays(seed.days());
        row.setSortOrder(order);
        policies.save(row);
        order += 10;
      }
    }
    return policies.findAllByOrderBySortOrderAscNameAsc();
  }

  private List<AnnouncementView> announcementList() {
    return announcements.findTop30ByOrderByCreatedAtDesc().stream().map(this::announcementView).toList();
  }

  private List<HrmLeaveRequest> mine(AuthenticatedUser user) {
    return leave.findByPersonIdOrderByCreatedAtDesc(user.id());
  }

  private List<HrmWfhRequest> pendingWfh(AuthenticatedUser user) {
    return wfh.findByPersonIdOrderByCreatedAtDesc(user.id()).stream().filter(row -> "Pending".equals(row.getStatus())).toList();
  }

  private int pendingCount(AuthenticatedUser user) {
    return (int) mine(user).stream().filter(row -> "Pending".equals(row.getStatus())).count() + pendingWfh(user).size();
  }

  private HrmAttendance today(AuthenticatedUser user) {
    return attendance.findByPersonIdAndDay(user.id(), LocalDate.now()).orElseGet(() -> {
      HrmAttendance row = new HrmAttendance();
      row.setPersonId(user.id());
      row.setDay(LocalDate.now());
      row.setStatus("Present");
      return row;
    });
  }

  private static void staff(AuthenticatedUser user) {
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a teacher or administrator can open HRM");
    }
  }

  private String leaveType(String raw) {
    String value = policyName(raw);
    policyRows();
    return policies.findByNameIgnoreCase(value)
        .map(HrmLeavePolicy::getName)
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Leave type is required"));
  }

  private static String policyName(String raw) {
    String value = raw == null ? "" : raw.trim();
    if (value.length() < 2 || value.length() > 40) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Leave type is required");
    }
    return value;
  }

  private static LocalDate requiredDate(LocalDate value, String message) {
    if (value == null) throw new ApiException(HttpStatus.BAD_REQUEST, message);
    return value;
  }

  private static String decision(String raw) {
    String value = raw == null ? "" : raw.trim();
    if (!value.equals("Approved") && !value.equals("Rejected")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose Approved or Rejected");
    }
    return value;
  }

  private static String clean(String raw, int max) {
    if (raw == null || raw.isBlank()) return null;
    String value = raw.trim();
    return value.length() > max ? value.substring(0, max) : value;
  }

  private static String name(AuthenticatedUser user) {
    if (user.fullName() == null || user.fullName().isBlank()) return user.email();
    return user.fullName();
  }

  private AttendanceView attendanceView(HrmAttendance row) {
    return new AttendanceView(row.getId(), row.getDay(), row.getInTime(), row.getOutTime(), row.getStatus());
  }

  private LeaveView leaveView(HrmLeaveRequest row) {
    return new LeaveView(row.getId(), row.getPersonId(), row.getPersonName(), row.getLeaveType(), row.getFromDate(), row.getToDate(), row.getReason(), row.getStatus(), row.getApproverRemarks(), row.getCreatedAt());
  }

  private WfhView wfhView(HrmWfhRequest row) {
    return new WfhView(row.getId(), row.getPersonId(), row.getPersonName(), row.getFromDate(), row.getToDate(), row.getNote(), row.getNotifyTo(), row.getStatus(), row.getApproverRemarks(), row.getCreatedAt());
  }

  private HolidayView holidayView(HrmHoliday row) {
    return new HolidayView(row.getId(), row.getHolidayDate(), row.getReason());
  }

  private PostView postView(HrmPost row) {
    return new PostView(row.getId(), row.getAuthorName(), row.getBody(), row.getCreatedAt());
  }

  private ReviewView reviewView(HrmReview row) {
    return new ReviewView(row.getId(), row.getReviewDate(), row.getRating(), row.getStrengths(), row.getImprovements(), row.getManagerRemarks(), row.getCreatedAt());
  }

  private PolicyView policyView(HrmLeavePolicy row) {
    return new PolicyView(row.getId(), row.getName(), row.getDays());
  }

  private AnnouncementView announcementView(HrmAnnouncement row) {
    return new AnnouncementView(row.getId(), row.getTitle(), row.getBody(), row.getAuthorName(), row.getCreatedAt());
  }

  private record PolicySeed(String name, int days) {}
}
