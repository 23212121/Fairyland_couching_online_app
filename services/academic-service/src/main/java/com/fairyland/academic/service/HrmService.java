package com.fairyland.academic.service;

import com.fairyland.academic.domain.HrmAnnouncement;
import com.fairyland.academic.domain.HrmAttendance;
import com.fairyland.academic.domain.HrmHoliday;
import com.fairyland.academic.domain.HrmLeavePolicy;
import com.fairyland.academic.domain.HrmLeaveRequest;
import com.fairyland.academic.domain.HrmObjective;
import com.fairyland.academic.domain.HrmPost;
import com.fairyland.academic.domain.HrmReview;
import com.fairyland.academic.domain.HrmWifiChallenge;
import com.fairyland.academic.domain.HrmWfhRequest;
import com.fairyland.academic.dto.HrmDtos.AnnouncementRequest;
import com.fairyland.academic.dto.HrmDtos.AttendanceSiteView;
import com.fairyland.academic.dto.HrmDtos.CampusSiteRequest;
import com.fairyland.academic.dto.HrmDtos.CampusSiteView;
import com.fairyland.academic.domain.HrmSchoolSite;
import com.fairyland.academic.dto.HrmDtos.ClockInRequest;
import com.fairyland.academic.dto.HrmDtos.ClockOutRequest;
import com.fairyland.academic.dto.HrmDtos.WifiHandshakeRequest;
import com.fairyland.academic.dto.HrmDtos.WifiHandshakeResponse;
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
import com.fairyland.academic.repo.HrmAnnouncementRepository;
import com.fairyland.academic.repo.HrmAttendanceRepository;
import com.fairyland.academic.repo.HrmHolidayRepository;
import com.fairyland.academic.repo.HrmLeavePolicyRepository;
import com.fairyland.academic.repo.HrmLeaveRepository;
import com.fairyland.academic.repo.HrmObjectiveRepository;
import com.fairyland.academic.repo.HrmPostRepository;
import com.fairyland.academic.repo.HrmReviewRepository;
import com.fairyland.academic.repo.HrmWifiChallengeRepository;
import com.fairyland.academic.repo.HrmWfhRepository;
import com.fairyland.academic.repo.HrmLeaveDayRepository;
import com.fairyland.academic.repo.HrmSchoolSiteRepository;
import com.fairyland.academic.domain.HrmLeaveDay;
import com.fairyland.academic.util.ClientIpUtils;
import com.fairyland.academic.util.GeoUtils;
import jakarta.servlet.http.HttpServletRequest;
import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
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
  private static final int SHIFT_MINUTES = 9 * 60;

  private final HrmAttendanceRepository attendance;
  private final HrmLeaveRepository leave;
  private final HrmWfhRepository wfh;
  private final HrmHolidayRepository holidays;
  private final HrmPostRepository posts;
  private final HrmReviewRepository reviews;
  private final HrmLeavePolicyRepository policies;
  private final HrmAnnouncementRepository announcements;
  private final HrmObjectiveRepository objectives;
  private final HrmWifiChallengeRepository wifiChallenges;
  private final HrmLeaveDayRepository leaveDays;
  private final HrmLeaveAdminService leaveAdmin;
  private final HrmSchoolSiteRepository schoolSites;
  private final FairylandProperties properties;

  @Autowired
  public HrmService(
      HrmAttendanceRepository attendance,
      HrmLeaveRepository leave,
      HrmWfhRepository wfh,
      HrmHolidayRepository holidays,
      HrmPostRepository posts,
      HrmReviewRepository reviews,
      HrmLeavePolicyRepository policies,
      HrmAnnouncementRepository announcements,
      HrmObjectiveRepository objectives,
      HrmWifiChallengeRepository wifiChallenges,
      HrmLeaveDayRepository leaveDays,
      HrmLeaveAdminService leaveAdmin,
      HrmSchoolSiteRepository schoolSites,
      FairylandProperties properties) {
    this.attendance = attendance;
    this.leave = leave;
    this.wfh = wfh;
    this.holidays = holidays;
    this.posts = posts;
    this.reviews = reviews;
    this.policies = policies;
    this.announcements = announcements;
    this.objectives = objectives;
    this.wifiChallenges = wifiChallenges;
    this.leaveDays = leaveDays;
    this.leaveAdmin = leaveAdmin;
    this.schoolSites = schoolSites;
    this.properties = properties;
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
    TeamStats team = teamStats(LocalDate.now().minusDays(7), user.id());
    return new BoardView(
        name(user),
        today == null ? null : today.getInTime(),
        today == null ? null : today.getOutTime(),
        attendance.findByPersonIdOrderByDayDesc(user.id()).stream().map(this::attendanceView).toList(),
        wfh.findByPersonIdOrderByCreatedAtDesc(user.id()).stream().map(this::wfhView).toList(),
        team.avgHours(),
        team.onTimePercent());
  }

  public AttendanceSiteView attendanceSite(AuthenticatedUser user) {
    staff(user);
    FairylandProperties.School site = properties.getSchool();
    CampusFence campus = campus();
    HrmAttendance today = attendance.findByPersonIdAndDay(user.id(), LocalDate.now()).orElse(null);
    return new AttendanceSiteView(
        campus.schoolName(),
        campus.latitude(),
        campus.longitude(),
        campus.radiusMeters(),
        site.isWifiVerificationRequired(),
        allowedSsids(site),
        campusIpVerificationEnabled(site),
        today != null && today.getInTime() != null,
        today == null ? null : today.getInTime(),
        today == null ? null : today.getOutTime(),
        "Server validates GPS against the campus pin set by admin. Clock-in and clock-out work only inside that radius. Network checks can be spoofed on the client; official attendance is recorded only after server verification.");
  }

  public CampusSiteView campusSite(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return campusView();
  }

  @Transactional
  public CampusSiteView saveCampusSite(AuthenticatedUser user, CampusSiteRequest body) {
    AccessGuard.requireAdmin(user);
    if (body == null || body.latitude() == null || body.longitude() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Latitude and longitude are required");
    }
    double lat = body.latitude();
    double lng = body.longitude();
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid latitude and longitude");
    }
    int radius = body.radiusMeters() == null ? 100 : body.radiusMeters();
    if (radius < 20 || radius > 2000) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Permitted radius must be between 20 and 2000 metres");
    }
    String name =
        body.schoolName() == null || body.schoolName().isBlank()
            ? properties.getSchool().getName()
            : body.schoolName().trim();
    HrmSchoolSite row = schoolSites.findFirstByOrderByUpdatedAtDesc().orElseGet(HrmSchoolSite::new);
    row.setSchoolName(name);
    row.setLatitude(lat);
    row.setLongitude(lng);
    row.setRadiusMeters(radius);
    row.setUpdatedBy(
        user.fullName() != null && !user.fullName().isBlank() ? user.fullName() : user.email());
    schoolSites.save(row);
    return campusView();
  }

  @Transactional
  public WifiHandshakeResponse wifiHandshake(
      AuthenticatedUser user, WifiHandshakeRequest body, HttpServletRequest httpRequest) {
    staff(user);
    FairylandProperties.School site = properties.getSchool();
    String ssid = body == null || body.reportedWifiSsid() == null ? "" : body.reportedWifiSsid().trim();
    String platform =
        body == null || body.clientPlatform() == null || body.clientPlatform().isBlank()
            ? "MOBILE"
            : body.clientPlatform().trim().toUpperCase(Locale.ROOT);
    boolean webClient = "WEB".equals(platform);
    String clientIp = ClientIpUtils.resolve(httpRequest);
    boolean ipVerified = campusIpAllowed(site, clientIp);
    if (site.isWifiVerificationRequired()) {
      if (ssid.isEmpty() && webClient && ipVerified) {
        ssid = "campus-ip";
      } else if (ssid.isEmpty()) {
        return new WifiHandshakeResponse(
            false,
            null,
            webClient
                ? "On web: choose an approved school Wi-Fi network and tap Verify, or use the campus internet connection."
                : "Connect to school Wi-Fi and report the network name.");
      } else if (!ssidAllowed(site, ssid)) {
        return new WifiHandshakeResponse(
            false,
            null,
            "This Wi-Fi network is not on the approved list. Use the school network or contact admin.");
      }
    }
    HrmWifiChallenge row = new HrmWifiChallenge();
    row.setPersonId(user.id());
    row.setToken(UUID.randomUUID().toString());
    row.setExpiresAt(Instant.now().plus(Duration.ofMinutes(10)));
    row.setConsumed(false);
    row.setReportedSsid(ssid.isEmpty() ? null : ssid);
    wifiChallenges.save(row);
    return new WifiHandshakeResponse(
        true,
        row.getToken(),
        site.isWifiVerificationRequired() ? "School Wi-Fi verified for clock-in." : "Wi-Fi check skipped by policy.");
  }

  @Transactional
  public AttendanceView clockIn(AuthenticatedUser user, ClockInRequest body) {
    staff(user);
    HrmAttendance row = today(user);
    if (row.getInTime() != null) {
      throw new ApiException(HttpStatus.CONFLICT, "Already clocked in");
    }
    FairylandProperties.School site = properties.getSchool();
    Double lat = body == null ? null : body.latitude();
    Double lng = body == null ? null : body.longitude();
    CampusFence campus = campus();
    int distanceM = requireInsideCampus(lat, lng, campus, "Clock-in");
    row.setCheckInLatitude(lat);
    row.setCheckInLongitude(lng);
    row.setServerDistanceMeters(distanceM);
    row.setLocationVerified(true);
    boolean wifiOk = true;
    String ssid = body == null || body.reportedWifiSsid() == null ? null : body.reportedWifiSsid().trim();
    if (site.isWifiVerificationRequired()) {
      String token = body == null ? null : body.wifiHandshakeToken();
      if (token == null || token.isBlank()) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Complete school Wi-Fi verification before clock-in");
      }
      HrmWifiChallenge challenge =
          wifiChallenges
              .findByTokenAndPersonIdAndConsumedFalse(token.trim(), user.id())
              .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Wi-Fi verification expired or invalid"));
      if (challenge.getExpiresAt().isBefore(Instant.now())) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Wi-Fi verification expired. Try again on school Wi-Fi.");
      }
      if (ssid != null && !ssid.isBlank() && !ssidAllowed(site, ssid)) {
        wifiOk = false;
      }
      challenge.setConsumed(true);
      wifiChallenges.save(challenge);
    }
    row.setWifiVerified(wifiOk);
    row.setReportedWifiSsid(ssid);
    row.setVerificationNote("loc=ok,dist=" + distanceM + "m,wifi=" + (wifiOk ? "ok" : "fail"));
    row.setInTime(LocalTime.now().withNano(0));
    row.setStatus("Present");
    return attendanceView(attendance.save(row));
  }

  @Transactional
  public AttendanceView clockOut(AuthenticatedUser user, ClockOutRequest body) {
    staff(user);
    HrmAttendance row = attendance.findByPersonIdAndDay(user.id(), LocalDate.now())
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Clock in first"));
    if (row.getInTime() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Clock in first");
    }
    if (row.getOutTime() != null) {
      throw new ApiException(HttpStatus.CONFLICT, "Already clocked out");
    }
    Double lat = body == null ? null : body.latitude();
    Double lng = body == null ? null : body.longitude();
    CampusFence campus = campus();
    int distanceM = requireInsideCampus(lat, lng, campus, "Clock-out");
    row.setCheckOutLatitude(lat);
    row.setCheckOutLongitude(lng);
    row.setCheckOutDistanceMeters(distanceM);
    row.setCheckOutLocationVerified(true);
    row.setOutTime(LocalTime.now().withNano(0));
    String note = row.getVerificationNote() == null ? "" : row.getVerificationNote() + "; ";
    row.setVerificationNote(note + "outLoc=ok,outDist=" + distanceM + "m");
    return attendanceView(attendance.save(row));
  }

  @Transactional
  public AttendanceView markPresent(AuthenticatedUser user, LocalDate day) {
    staff(user);
    if (day == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Day is required");
    }
    if (day.isAfter(LocalDate.now())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Cannot mark future days");
    }
    HrmAttendance row = attendance.findByPersonIdAndDay(user.id(), day).orElseGet(HrmAttendance::new);
    row.setPersonId(user.id());
    row.setDay(day);
    row.setStatus("Present");
    if (row.getInTime() == null) {
      row.setInTime(LocalTime.of(10, 0));
    }
    return attendanceView(attendance.save(row));
  }

  @Transactional
  public AttendanceView adjustLogs(AuthenticatedUser user, com.fairyland.academic.dto.HrmDtos.AttendanceAdjustRequest body) {
    staff(user);
    LocalDate day = requiredDate(body.day(), "Day is required");
    if (day.isAfter(LocalDate.now())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Cannot adjust future days");
    }
    LocalTime in = body.inTime();
    LocalTime out = body.outTime();
    if (in == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Clock-in time is required");
    }
    if (out != null && out.isBefore(in)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Clock-out must be after clock-in");
    }
    HrmAttendance row = attendance.findByPersonIdAndDay(user.id(), day).orElseGet(HrmAttendance::new);
    row.setPersonId(user.id());
    row.setDay(day);
    row.setInTime(in.withNano(0));
    row.setOutTime(out == null ? null : out.withNano(0));
    row.setStatus("Present");
    if (body.note() != null && !body.note().isBlank()) {
      row.setVerificationNote(clean(body.note(), 500));
    }
    return attendanceView(attendance.save(row));
  }

  public LeaveBoard leaveBoard(AuthenticatedUser user) {
    staff(user);
    List<HrmLeaveRequest> rows = mine(user);
    return new LeaveBoard(
        balances(user),
        rows.stream().filter(row -> "Pending".equals(row.getStatus()) || "RevisionRequested".equals(row.getStatus()) || "CancelRequested".equals(row.getStatus())).map(this::leaveView).toList(),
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
    String duration = body.duration() == null || body.duration().isBlank() ? "FULL" : body.duration().trim().toUpperCase();
    if ("FIRST_HALF".equals(duration) || "SECOND_HALF".equals(duration)) {
      if (!from.equals(to)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Half-day leave must be a single date");
      }
    }
    Set<LocalDate> holidayDates = holidays.findAllByOrderByHolidayDateAsc().stream()
        .map(HrmHoliday::getHolidayDate)
        .filter(java.util.Objects::nonNull)
        .collect(java.util.stream.Collectors.toSet());
    int days = workingLeaveDays(from, to, holidayDates);
    if (days == 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Those dates are weekly offs or holidays. Leave is not deducted for them.");
    }
    if ("FIRST_HALF".equals(duration) || "SECOND_HALF".equals(duration)) {
      days = Math.max(1, days);
    }
    for (HrmLeaveRequest existing : mine(user)) {
      if ("Cancelled".equals(existing.getStatus()) || "Rejected".equals(existing.getStatus()) || "Withdrawn".equals(existing.getStatus())) {
        continue;
      }
      if (!existing.getToDate().isBefore(from) && !existing.getFromDate().isAfter(to)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "This overlaps an existing " + existing.getStatus().toLowerCase() + " leave request");
      }
    }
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
    row.setOriginalFromDate(from);
    row.setOriginalToDate(to);
    row.setDepartment(HrmLeaveAdminService.departmentFor(user.role()));
    row.setPublicCode(leaveAdmin.nextCode());
    row.setReason(clean(body.reason(), 500));
    row.setDuration(duration);
    row.setContactDetails(clean(body.contactDetails(), 80));
    row.setHandoverNotes(clean(body.handoverNotes(), 500));
    row.setStatus("Pending");
    HrmLeaveRequest saved = leave.save(row);
    leaveAdmin.onSubmitted(user, saved);
    return leaveView(saved);
  }

  private static int workingLeaveDays(LocalDate from, LocalDate to, Set<LocalDate> holidayDates) {
    int count = 0;
    for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
      if (day.getDayOfWeek() == java.time.DayOfWeek.SATURDAY || day.getDayOfWeek() == java.time.DayOfWeek.SUNDAY) continue;
      if (holidayDates.contains(day)) continue;
      count++;
    }
    return count;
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

  public ObjectivesBoardView objectivesBoard(AuthenticatedUser user) {
    staff(user);
    List<HrmObjective> rows = objectives.findByPersonIdOrderByTimeframeDescDueDateAsc(user.id());
    List<ObjectiveView> views = rows.stream().map(this::objectiveView).toList();
    Set<String> timeframes = new LinkedHashSet<>();
    for (HrmObjective row : rows) {
      timeframes.add(row.getTimeframe());
    }
    if (timeframes.isEmpty()) {
      timeframes.add(String.valueOf(LocalDate.now().getYear()));
    }
    int average = views.isEmpty() ? 0 : (int) Math.round(views.stream().mapToInt(ObjectiveView::progressPercent).average().orElse(0));
    int notStarted = 0;
    int onTrack = 0;
    int atRisk = 0;
    int closed = 0;
    int needsAttention = 0;
    for (ObjectiveView view : views) {
      switch (normalizeStatus(view.status())) {
        case "Not started" -> notStarted++;
        case "On track" -> onTrack++;
        case "At risk" -> atRisk++;
        case "Closed" -> closed++;
        default -> needsAttention++;
      }
    }
    return new ObjectivesBoardView(
        name(user),
        average,
        notStarted,
        onTrack,
        atRisk,
        closed,
        needsAttention,
        new ArrayList<>(timeframes),
        views);
  }

  @Transactional
  public ObjectiveView addObjective(AuthenticatedUser user, ObjectiveRequest body) {
    staff(user);
    String title = clean(body.title(), 500);
    if (title == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Objective title is required");
    }
    String type = objectiveType(body.objectiveType());
    String timeframe = timeframe(body.timeframe());
    String status = objectiveStatus(body.status());
    String visibility = visibility(body.visibility());
    LocalDate due = requiredDate(body.dueDate(), "Due date is required");
    int weight = body.weightPercent() == null ? 0 : body.weightPercent();
    if (weight < 0 || weight > 100) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Weight must be between 0 and 100");
    }
    int progress = body.progressPercent() == null ? 0 : body.progressPercent();
    if (progress < 0 || progress > 100) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Progress must be between 0 and 100");
    }
    int target = body.targetPercent() == null ? 100 : body.targetPercent();
    if (target < 1 || target > 100) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Target must be between 1 and 100");
    }
    HrmObjective row = new HrmObjective();
    row.setPersonId(user.id());
    row.setOwnerName(name(user));
    row.setTitle(title);
    row.setObjectiveType(type);
    row.setTimeframe(timeframe);
    row.setStatus(status);
    row.setWeightPercent(weight);
    row.setVisibility(visibility);
    row.setDueDate(due);
    row.setProgressPercent(progress);
    row.setTargetPercent(target);
    row.setTags(clean(body.tags(), 300));
    row.setKeyResults(clean(body.keyResults(), 4000));
    row.setInitiatives(clean(body.initiatives(), 4000));
    return objectiveView(objectives.save(row));
  }

  @Transactional
  public ObjectiveView updateObjectiveProgress(AuthenticatedUser user, UUID id, int progressPercent) {
    staff(user);
    if (progressPercent < 0 || progressPercent > 100) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Progress must be between 0 and 100");
    }
    HrmObjective row = objectives.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Objective not found"));
    if (!row.getPersonId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only update your objectives");
    }
    row.setProgressPercent(progressPercent);
    if (progressPercent >= row.getTargetPercent() && !"Closed".equals(row.getStatus())) {
      row.setStatus("On track");
    }
    return objectiveView(objectives.save(row));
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
  public LeaveView cancelLeave(AuthenticatedUser user, UUID id) {
    staff(user);
    HrmLeaveRequest row = leave.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Leave request not found"));
    boolean owner = row.getPersonId().equals(user.id());
    if (!owner && !user.role().isAdmin()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only cancel your own leave");
    }
    if (!"Pending".equals(row.getStatus())
        && !"Approved".equals(row.getStatus())
        && !"PartiallyApproved".equals(row.getStatus())
        && !"RevisionRequested".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only pending or approved leave can be cancelled");
    }
    LocalDate start = row.getApprovedFromDate() != null ? row.getApprovedFromDate() : row.getFromDate();
    if (("Approved".equals(row.getStatus()) || "PartiallyApproved".equals(row.getStatus()))
        && start != null
        && start.isBefore(LocalDate.now())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Past leave cannot be cancelled");
    }
    if (("Approved".equals(row.getStatus()) || "PartiallyApproved".equals(row.getStatus())) && owner && !user.role().isAdmin()) {
      leaveAdmin.onCancelRequested(user, row);
      row.setStatus("CancelRequested");
      row.setApproverRemarks("Cancellation requested by employee");
      return leaveView(leave.save(row));
    }
    leaveAdmin.onEmployeeCancel(user, row);
    row.setStatus("Cancelled");
    row.setApproverRemarks(owner ? "Cancelled by employee" : "Cancelled by administrator");
    return leaveView(leave.save(row));
  }

  @Transactional
  public LeaveView decideLeave(AuthenticatedUser user, UUID id, DecisionRequest body) {
    AccessGuard.requireAdmin(user);
    HrmLeaveRequest row = leave.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Leave request not found"));
    return leaveAdmin.managerDecide(user, id, decision(body.status()), body.remarks());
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
        leave.findAllByOrderByCreatedAtDesc().stream().map(this::leaveView).toList(),
        leaveAdmin.canOverride(user));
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
        .filter(row -> "Approved".equals(row.getStatus())
            || "Pending".equals(row.getStatus())
            || "PartiallyApproved".equals(row.getStatus())
            || "RevisionRequested".equals(row.getStatus())
            || "CancelRequested".equals(row.getStatus()))
        .toList();
    return policyRows().stream().map(policy -> {
      int used = 0;
      for (HrmLeaveRequest row : counted) {
        if (!policy.getName().equals(row.getLeaveType()) || row.getFromDate() == null || row.getFromDate().getYear() != year) {
          continue;
        }
        List<HrmLeaveDay> dayRows = leaveDays.findByRequestIdOrderByDayAsc(row.getId());
        if (dayRows.isEmpty()) {
          used += (int) ChronoUnit.DAYS.between(row.getFromDate(), row.getToDate()) + 1;
          continue;
        }
        used += (int) dayRows.stream()
            .filter(item -> "Approved".equals(item.getDayStatus())
                || ("Requested".equals(item.getDayStatus()) && ("Pending".equals(row.getStatus()) || "RevisionRequested".equals(row.getStatus()))))
            .count();
      }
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

  private record TeamStats(String avgHours, Integer onTimePercent) {}

  private TeamStats teamStats(LocalDate from, UUID excludePersonId) {
    List<HrmAttendance> rows = attendance.findByDayGreaterThanEqual(from).stream()
        .filter(row -> row.getInTime() != null && (excludePersonId == null || !excludePersonId.equals(row.getPersonId())))
        .toList();
    if (rows.isEmpty()) {
      return new TeamStats(null, null);
    }
    int totalMin = rows.stream().mapToInt(this::workedMinutes).sum();
    int onTime = (int) rows.stream()
        .filter(row -> row.getInTime() != null && row.getInTime().toSecondOfDay() / 60 <= 10 * 60)
        .count();
    return new TeamStats(hoursLabel(totalMin / rows.size()), (int) Math.round(onTime * 100.0 / rows.size()));
  }

  private static String hoursLabel(int minutes) {
    int safe = Math.max(0, minutes);
    return (safe / 60) + "h " + (safe % 60) + "m";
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

  private CampusFence campus() {
    FairylandProperties.School yaml = properties.getSchool();
    return schoolSites
        .findFirstByOrderByUpdatedAtDesc()
        .map(
            row ->
                new CampusFence(
                    row.getSchoolName(),
                    row.getLatitude(),
                    row.getLongitude(),
                    row.getRadiusMeters() == null ? yaml.getRadiusMeters() : row.getRadiusMeters(),
                    true,
                    row.getUpdatedAt(),
                    row.getUpdatedBy()))
        .orElseGet(
            () ->
                new CampusFence(
                    yaml.getName(),
                    yaml.getLatitude(),
                    yaml.getLongitude(),
                    yaml.getRadiusMeters(),
                    false,
                    null,
                    null));
  }

  private CampusSiteView campusView() {
    CampusFence fence = campus();
    return new CampusSiteView(
        fence.schoolName(),
        fence.latitude(),
        fence.longitude(),
        fence.radiusMeters(),
        fence.saved(),
        fence.updatedAt(),
        fence.updatedBy());
  }

  private static int requireInsideCampus(Double lat, Double lng, CampusFence campus, String action) {
    if (lat == null || lng == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Location is required for " + action.toLowerCase(Locale.ROOT));
    }
    int distanceM = (int) Math.round(GeoUtils.distanceMeters(lat, lng, campus.latitude(), campus.longitude()));
    if (distanceM > campus.radiusMeters()) {
      throw new ApiException(
          HttpStatus.BAD_REQUEST,
          "You are outside the permitted school area ("
              + distanceM
              + " m from campus, limit "
              + campus.radiusMeters()
              + " m). "
              + action
              + " is allowed only at the location set by admin.");
    }
    return distanceM;
  }

  private record CampusFence(
      String schoolName,
      double latitude,
      double longitude,
      int radiusMeters,
      boolean saved,
      Instant updatedAt,
      String updatedBy) {}

  private static List<String> allowedSsids(FairylandProperties.School site) {
    if (site.getAllowedWifiSsids() == null || site.getAllowedWifiSsids().isBlank()) {
      return List.of();
    }
    return List.of(site.getAllowedWifiSsids().split(",")).stream().map(String::trim).filter(s -> !s.isEmpty()).toList();
  }

  private static boolean ssidAllowed(FairylandProperties.School site, String ssid) {
    String normalized = ssid.trim().toLowerCase(Locale.ROOT);
    if ("campus-ip".equals(normalized)) {
      return true;
    }
    for (String allowed : allowedSsids(site)) {
      if (allowed.toLowerCase(Locale.ROOT).equals(normalized)) {
        return true;
      }
    }
    return false;
  }

  private static boolean campusIpVerificationEnabled(FairylandProperties.School site) {
    return !allowedPublicIps(site).isEmpty();
  }

  private static List<String> allowedPublicIps(FairylandProperties.School site) {
    if (site.getAllowedPublicIps() == null || site.getAllowedPublicIps().isBlank()) {
      return List.of();
    }
    return List.of(site.getAllowedPublicIps().split(",")).stream().map(String::trim).filter(s -> !s.isEmpty()).toList();
  }

  private static boolean campusIpAllowed(FairylandProperties.School site, String clientIp) {
    if (clientIp == null || clientIp.isBlank()) {
      return false;
    }
    String normalized = clientIp.trim();
    for (String allowed : allowedPublicIps(site)) {
      if (allowed.equals(normalized)) {
        return true;
      }
    }
    return false;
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
    int worked = workedMinutes(row);
    int percent = SHIFT_MINUTES <= 0 ? 0 : Math.min(100, (int) Math.round(worked * 100.0 / SHIFT_MINUTES));
    return new AttendanceView(
        row.getId(),
        row.getDay(),
        row.getInTime(),
        row.getOutTime(),
        row.getStatus(),
        worked,
        SHIFT_MINUTES,
        percent,
        row.getCheckInLatitude(),
        row.getCheckInLongitude(),
        row.getServerDistanceMeters(),
        row.getLocationVerified(),
        row.getCheckOutLatitude(),
        row.getCheckOutLongitude(),
        row.getCheckOutDistanceMeters(),
        row.getCheckOutLocationVerified(),
        row.getVerificationNote());
  }

  private int workedMinutes(HrmAttendance row) {
    if (row.getInTime() == null) {
      return 0;
    }
    LocalTime end = row.getOutTime();
    if (end == null && LocalDate.now().equals(row.getDay())) {
      end = LocalTime.now().withNano(0);
    }
    if (end == null) {
      return 0;
    }
    long minutes = Duration.between(row.getInTime(), end).toMinutes();
    return (int) Math.max(0, minutes);
  }

  private LeaveView leaveView(HrmLeaveRequest row) {
    return leaveAdmin.toView(row, false);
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

  private ObjectiveView objectiveView(HrmObjective row) {
    return new ObjectiveView(
        row.getId(),
        row.getTitle(),
        row.getObjectiveType(),
        row.getTimeframe(),
        row.getStatus(),
        row.getWeightPercent(),
        row.getVisibility(),
        row.getOwnerName(),
        initials(row.getOwnerName()),
        row.getDueDate(),
        row.getProgressPercent(),
        row.getTargetPercent(),
        lineCount(row.getKeyResults()),
        lineCount(row.getInitiatives()),
        row.getTags(),
        row.getKeyResults(),
        row.getInitiatives(),
        row.getCreatedAt());
  }

  private static int lineCount(String raw) {
    if (raw == null || raw.isBlank()) {
      return 0;
    }
    int count = 0;
    for (String line : raw.split("\\R")) {
      if (!line.isBlank()) {
        count++;
      }
    }
    return count;
  }

  private static String initials(String name) {
    if (name == null || name.isBlank()) {
      return "?";
    }
    String[] parts = name.trim().split("\\s+");
    if (parts.length == 1) {
      return parts[0].substring(0, Math.min(2, parts[0].length())).toUpperCase(Locale.ROOT);
    }
    return ("" + parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase(Locale.ROOT);
  }

  private static String objectiveType(String raw) {
    String value = raw == null ? "" : raw.trim();
    return switch (value) {
      case "Business", "Department", "Individual" -> value;
      default -> "Individual";
    };
  }

  private static String objectiveStatus(String raw) {
    return normalizeStatus(raw == null ? "Not started" : raw.trim());
  }

  private static String normalizeStatus(String raw) {
    String value = raw == null ? "" : raw.trim();
    return switch (value) {
      case "Not started", "On track", "At risk", "Closed", "Needs attention" -> value;
      default -> "Needs attention";
    };
  }

  private static String visibility(String raw) {
    String value = raw == null ? "" : raw.trim();
    return "Team".equals(value) ? "Team" : "Individual";
  }

  private static String timeframe(String raw) {
    if (raw == null || raw.isBlank()) {
      return String.valueOf(LocalDate.now().getYear());
    }
    String value = raw.trim();
    if (value.length() > 20) {
      return value.substring(0, 20);
    }
    return value;
  }

  private PolicyView policyView(HrmLeavePolicy row) {
    return new PolicyView(row.getId(), row.getName(), row.getDays());
  }

  private AnnouncementView announcementView(HrmAnnouncement row) {
    return new AnnouncementView(row.getId(), row.getTitle(), row.getBody(), row.getAuthorName(), row.getCreatedAt());
  }

  private record PolicySeed(String name, int days) {}
}
