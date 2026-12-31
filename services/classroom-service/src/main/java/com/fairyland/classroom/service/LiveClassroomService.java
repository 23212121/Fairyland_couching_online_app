package com.fairyland.classroom.service;

import com.fairyland.classroom.domain.LiveClass;
import com.fairyland.classroom.domain.LiveClassAttendance;
import com.fairyland.classroom.domain.LiveClassMessage;
import com.fairyland.classroom.domain.LiveClassStudent;
import com.fairyland.classroom.repo.LiveClassAttendanceRepository;
import com.fairyland.classroom.repo.LiveClassMessageRepository;
import com.fairyland.classroom.repo.LiveClassRepository;
import com.fairyland.classroom.repo.LiveClassStudentRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.BatchInfo;
import com.fairyland.common.dto.InternalDtos.CourseInfo;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.events.DomainEvents.ClassNoticeEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class LiveClassroomService {
  private static final int MESSAGE_MAX = 2000;
  private static final long MESSAGE_COOLDOWN_MS = 1500;
  private final LiveClassRepository classes;
  private final LiveClassStudentRepository assigned;
  private final LiveClassMessageRepository messages;
  private final LiveClassAttendanceRepository attendance;
  private final AcademicClient academic;
  private final IdentityClient identity;
  private final EventPublisher events;
  private final Map<String, Long> lastMessageAt = new ConcurrentHashMap<>();

  public LiveClassroomService(
      LiveClassRepository classes,
      LiveClassStudentRepository assigned,
      LiveClassMessageRepository messages,
      LiveClassAttendanceRepository attendance,
      AcademicClient academic,
      IdentityClient identity,
      EventPublisher events) {
    this.classes = classes;
    this.assigned = assigned;
    this.messages = messages;
    this.attendance = attendance;
    this.academic = academic;
    this.identity = identity;
    this.events = events;
  }

  public record HubView(
      String role,
      List<ClassCard> live,
      List<ClassCard> upcoming,
      List<ClassCard> completed,
      List<ClassCard> cancelled,
      Overview overview) {}

  public record Overview(long total, long live, long scheduled, long completed) {}

  public record ClassCard(
      UUID id,
      UUID courseId,
      UUID subjectId,
      String title,
      String topic,
      String description,
      Instant startAt,
      Instant endAt,
      UUID teacherId,
      String teacherName,
      String className,
      String sectionName,
      String subjectName,
      String courseTitle,
      UUID catalogSubjectId,
      UUID batchId,
      String batchName,
      String status,
      String accessType,
      boolean recordingEnabled,
      boolean chatEnabled,
      int eligibleCount,
      boolean joinable,
      boolean host) {}

  public record MessageView(
      UUID id,
      UUID liveClassId,
      UUID studentUserId,
      String studentName,
      UUID parentMessageId,
      String senderType,
      String body,
      boolean answered,
      Instant createdAt) {}

  public record AttendanceView(
      UUID studentUserId,
      Instant joinedAt,
      Instant leftAt,
      long durationSeconds,
      int percent) {}

  public HubView hub(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    List<LiveClass> rows;
    if (user.role().isAdmin()) {
      rows = classes.findAllByOrderByStartAtDesc();
    } else if (user.role() == Role.TEACHER) {
      rows = classes.findByTeacherIdOrderByStartAtDesc(user.id());
    } else {
      rows = classes.findAllByOrderByStartAtDesc();
    }
    List<ClassCard> live = new ArrayList<>();
    List<ClassCard> upcoming = new ArrayList<>();
    List<ClassCard> completed = new ArrayList<>();
    List<ClassCard> cancelled = new ArrayList<>();
    for (LiveClass row : rows) {
      if (!visible(user, row)) {
        continue;
      }
      ClassCard card = card(user, row);
      switch (card.status()) {
        case "LIVE", "PAUSED" -> live.add(card);
        case "CANCELLED" -> cancelled.add(card);
        case "ENDED" -> completed.add(card);
        default -> upcoming.add(card);
      }
    }
    return new HubView(
        user.role().name(),
        live,
        upcoming,
        completed,
        cancelled,
        new Overview(
            live.size() + upcoming.size() + completed.size() + cancelled.size(),
            live.size(),
            upcoming.size(),
            completed.size()));
  }

  public ClassCard detail(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireClass(classId);
    if (!visible(user, live)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You are not allowed to see this class");
    }
    return card(user, live);
  }

  @Transactional
  public void allocate(LiveClass live, List<UUID> studentIds) {
    if (!"SELECTED".equalsIgnoreCase(blank(live.getStudentSelection(), "ALL"))) {
      return;
    }
    if (studentIds == null || studentIds.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the students who may attend");
    }
    for (UUID studentId : studentIds) {
      if (assigned.findByLiveClassIdAndStudentUserId(live.getId(), studentId).isPresent()) {
        continue;
      }
      LiveClassStudent row = new LiveClassStudent();
      row.setLiveClassId(live.getId());
      row.setStudentUserId(studentId);
      row.setStatus("ASSIGNED");
      assigned.save(row);
    }
  }

  @Transactional
  public ClassCard start(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireAssignedTeacher(user, classId);
    String status = effectiveStatus(live);
    if ("CANCELLED".equals(status) || "ENDED".equals(status)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This class cannot be started");
    }
    String stored = blank(live.getStatus(), "").toUpperCase(Locale.ROOT);
    if ("LIVE".equals(stored) || "PAUSED".equals(stored)) {
      return card(user, live);
    }
    markStarted(live);
    return card(user, live);
  }

  @Transactional
  public int autoStartDue() {
    Instant now = Instant.now();
    int started = 0;
    for (LiveClass live : classes.findDueToAutoStart(now)) {
      String stored = blank(live.getStatus(), "SCHEDULED").toUpperCase(Locale.ROOT);
      if (!"SCHEDULED".equals(stored)) {
        continue;
      }
      if (live.getStartAt() == null || live.getEndAt() == null) {
        continue;
      }
      if (now.isBefore(live.getStartAt()) || !now.isBefore(live.getEndAt())) {
        continue;
      }
      markStarted(live);
      started++;
    }
    return started;
  }

  private void markStarted(LiveClass live) {
    live.setStatus("LIVE");
    if (live.getStartedAt() == null) {
      live.setStartedAt(Instant.now());
    }
    classes.save(live);
    events.publish("class.started", noticeEvent(live, noticeRecipients(live)));
  }

  @Transactional
  public ClassCard pause(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireHost(user, classId);
    if (!"LIVE".equals(effectiveStatus(live))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only a live class can be paused");
    }
    live.setStatus("PAUSED");
    classes.save(live);
    return card(user, live);
  }

  @Transactional
  public ClassCard resume(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireHost(user, classId);
    if (!"PAUSED".equals(effectiveStatus(live))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only a paused class can be resumed");
    }
    live.setStatus("LIVE");
    classes.save(live);
    return card(user, live);
  }

  @Transactional
  public ClassCard end(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireHost(user, classId);
    live.setStatus("ENDED");
    live.setEndedAt(Instant.now());
    classes.save(live);
    closeOpenAttendance(live.getId(), live.getEndedAt());
    return card(user, live);
  }

  @Transactional
  public ClassCard cancel(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireHost(user, classId);
    String status = effectiveStatus(live);
    if ("LIVE".equals(status) || "ENDED".equals(status)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End the live session instead of cancelling");
    }
    live.setStatus("CANCELLED");
    classes.save(live);
    List<UUID> recipients = noticeRecipients(live);
    events.publish("class.cancelled", noticeEvent(live, recipients));
    return card(user, live);
  }

  @Transactional
  public ClassCard setChat(AuthenticatedUser user, UUID classId, boolean enabled) {
    LiveClass live = requireHost(user, classId);
    live.setChatEnabled(enabled);
    classes.save(live);
    return card(user, live);
  }

  public void assertCanJoin(AuthenticatedUser user, LiveClass live) {
    if (user.role().isAdmin() || user.id().equals(live.getTeacherId())) {
      return;
    }
    if (!eligible(user, live)) {
      throw new ApiException(HttpStatus.FORBIDDEN, denyReason(user, live));
    }
    String status = effectiveStatus(live);
    if ("CANCELLED".equals(status) || "ENDED".equals(status)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This class is not open");
    }
    if ("SCHEDULED".equals(status)) {
      Instant open = live.getStartAt().minus(Duration.ofMinutes(10));
      Instant now = Instant.now();
      if (now.isBefore(open) || now.isAfter(live.getEndAt())) {
        throw new ApiException(HttpStatus.FORBIDDEN, "Wait for the teacher to start this live class");
      }
    }
  }

  @Transactional
  public void markJoined(AuthenticatedUser user, LiveClass live) {
    if (user.role() != Role.STUDENT) {
      return;
    }
    if (attendance.findFirstByLiveClassIdAndStudentUserIdAndLeftAtIsNullOrderByJoinedAtDesc(live.getId(), user.id()).isPresent()) {
      return;
    }
    LiveClassAttendance row = new LiveClassAttendance();
    row.setLiveClassId(live.getId());
    row.setStudentUserId(user.id());
    row.setJoinedAt(Instant.now());
    row.setDurationSeconds(0);
    attendance.save(row);
  }

  @Transactional
  public void markLeft(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireClass(classId);
    if (user.role() != Role.STUDENT) {
      return;
    }
    LiveClassAttendance open = attendance
        .findFirstByLiveClassIdAndStudentUserIdAndLeftAtIsNullOrderByJoinedAtDesc(live.getId(), user.id())
        .orElse(null);
    if (open == null) {
      return;
    }
    Instant left = Instant.now();
    open.setLeftAt(left);
    open.setDurationSeconds(Math.max(0, Duration.between(open.getJoinedAt(), left).getSeconds()));
    attendance.save(open);
  }

  public List<MessageView> myMessages(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireClass(classId);
    assertCanReadMessages(user, live);
    if (user.role() == Role.STUDENT) {
      return messages.findByLiveClassIdAndStudentUserIdOrderByCreatedAtAsc(classId, user.id()).stream()
          .map(this::messageView)
          .toList();
    }
    requireHost(user, classId);
    return messages.findByLiveClassIdOrderByCreatedAtAsc(classId).stream().map(this::messageView).toList();
  }

  private void assertCanReadMessages(AuthenticatedUser user, LiveClass live) {
    if (user.role().isAdmin() || user.id().equals(live.getTeacherId())) {
      return;
    }
    if (!eligible(user, live)) {
      throw new ApiException(HttpStatus.FORBIDDEN, denyReason(user, live));
    }
  }

  public List<MessageView> unanswered(AuthenticatedUser user, UUID classId) {
    requireHost(user, classId);
    return messages.findByLiveClassIdAndAnsweredFalseAndSenderTypeOrderByCreatedAtAsc(classId, "STUDENT").stream()
        .map(this::messageView)
        .toList();
  }

  @Transactional
  public MessageView sendStudentMessage(AuthenticatedUser user, UUID classId, String body) {
    if (user.role() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only students send questions from this panel");
    }
    LiveClass live = requireClass(classId);
    assertCanJoin(user, live);
    if (live.getChatEnabled() != null && !live.getChatEnabled()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Chat is disabled for this class");
    }
    String text = cleanMessage(body);
    throttle(user.id(), classId);
    LiveClassMessage row = new LiveClassMessage();
    row.setLiveClassId(classId);
    row.setStudentUserId(user.id());
    row.setTeacherId(live.getTeacherId());
    row.setSenderType("STUDENT");
    row.setBody(text);
    row.setStudentName(user.fullName());
    row.setAnswered(false);
    messages.save(row);
    return messageView(row);
  }

  @Transactional
  public MessageView reply(AuthenticatedUser user, UUID classId, UUID messageId, String body) {
    LiveClass live = requireHost(user, classId);
    LiveClassMessage parent = messages.findById(messageId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Message not found"));
    if (!parent.getLiveClassId().equals(classId)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Message not found");
    }
    String text = cleanMessage(body);
    LiveClassMessage row = new LiveClassMessage();
    row.setLiveClassId(classId);
    row.setStudentUserId(parent.getStudentUserId());
    row.setTeacherId(live.getTeacherId());
    row.setParentMessageId(parent.getId());
    row.setSenderType("TEACHER");
    row.setBody(text);
    row.setStudentName(parent.getStudentName());
    row.setAnswered(true);
    messages.save(row);
    parent.setAnswered(true);
    messages.save(parent);
    return messageView(row);
  }

  @Transactional
  public MessageView markAnswered(AuthenticatedUser user, UUID classId, UUID messageId, boolean answered) {
    requireHost(user, classId);
    LiveClassMessage row = messages.findById(messageId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Message not found"));
    if (!row.getLiveClassId().equals(classId)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Message not found");
    }
    row.setAnswered(answered);
    return messageView(messages.save(row));
  }

  public List<AttendanceView> attendance(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireHost(user, classId);
    long planned = Math.max(1, Duration.between(live.getStartAt(), live.getEndAt()).getSeconds());
    return attendance.findByLiveClassIdOrderByJoinedAtAsc(classId).stream()
        .map(row -> {
          long seconds = row.getDurationSeconds();
          if (row.getLeftAt() == null) {
            seconds = Math.max(0, Duration.between(row.getJoinedAt(), Instant.now()).getSeconds());
          }
          int percent = (int) Math.min(100, Math.round(100.0 * seconds / planned));
          return new AttendanceView(row.getStudentUserId(), row.getJoinedAt(), row.getLeftAt(), seconds, percent);
        })
        .toList();
  }

  public boolean eligible(AuthenticatedUser user, LiveClass live) {
    if (user.role().isAdmin() || user.id().equals(live.getTeacherId())) {
      return true;
    }
    if (user.role() != Role.STUDENT) {
      return false;
    }
    if ("SELECTED".equalsIgnoreCase(blank(live.getStudentSelection(), "ALL"))
        && assigned.findByLiveClassIdAndStudentUserId(live.getId(), user.id()).isEmpty()) {
      return false;
    }
    AccessInfo access = academic.access(live.getCourseId(), user.id(), user.role());
    AccessState state = access.state();
    String type = blank(live.getAccessType(), "PAID").toUpperCase(Locale.ROOT);
    if (state == AccessState.ENDED) {
      return false;
    }
    if (state == AccessState.NOT_ENROLLED || state == AccessState.NOT_ASSIGNED) {
      if ("FREE".equals(type)) {
        try {
          CourseInfo course = academic.course(live.getCourseId());
          return course.free() && course.published();
        } catch (RuntimeException ex) {
          return false;
        }
      }
      return false;
    }
    if ("PAID".equals(type)) {
      return state == AccessState.ACTIVE;
    }
    return state == AccessState.ACTIVE || state == AccessState.NOT_STARTED;
  }

  private boolean visible(AuthenticatedUser user, LiveClass live) {
    if (user.role().isAdmin()) {
      return true;
    }
    if (user.role() == Role.TEACHER) {
      return user.id().equals(live.getTeacherId());
    }
    return eligible(user, live);
  }

  private ClassCard card(AuthenticatedUser user, LiveClass live) {
    SubjectInfo subject = null;
    try {
      subject = academic.subject(live.getSubjectId());
    } catch (RuntimeException ignored) {
    }
    String status = effectiveStatus(live);
    boolean assignedTeacher = user.id().equals(live.getTeacherId());
    boolean host = assignedTeacher || user.role().isAdmin();
    boolean joinable = host
        ? !"CANCELLED".equals(status) && !"ENDED".equals(status)
        : eligible(user, live) && ("LIVE".equals(status) || "PAUSED".equals(status));
    int count = "SELECTED".equalsIgnoreCase(blank(live.getStudentSelection(), "ALL"))
        ? (int) assigned.countByLiveClassId(live.getId())
        : recipientCount(live);
    String batchName = null;
    String subjectName = subject == null ? null : subject.title();
    String courseTitle = subject == null ? live.getClassName() : subject.courseTitle();
    return new ClassCard(
        live.getId(),
        live.getCourseId(),
        live.getSubjectId(),
        live.getTitle(),
        live.getTopic(),
        live.getDescription(),
        live.getStartAt(),
        live.getEndAt(),
        live.getTeacherId(),
        teacherName(live.getTeacherId()),
        live.getClassName(),
        live.getSectionName(),
        subjectName,
        courseTitle,
        live.getCatalogSubjectId(),
        live.getBatchId(),
        batchName,
        status,
        blank(live.getAccessType(), "PAID"),
        Boolean.TRUE.equals(live.getRecordingEnabled()),
        live.getChatEnabled() == null || live.getChatEnabled(),
        count,
        joinable,
        host);
  }

  public List<UUID> noticeRecipients(LiveClass live) {
    return eligibleStudentIds(live);
  }

  public ClassNoticeEvent noticeEvent(LiveClass live, List<UUID> recipients) {
    String courseTitle = blankToNull(live.getClassName());
    String subjectTitle = blankToNull(live.getSectionName());
    try {
      SubjectInfo subject = academic.subject(live.getSubjectId());
      if (subject != null) {
        if (courseTitle == null) {
          courseTitle = subject.courseTitle();
        }
        if (subjectTitle == null) {
          subjectTitle = subject.title();
        }
      }
    } catch (RuntimeException ignored) {
    }
    return new ClassNoticeEvent(
        live.getId(),
        live.getCourseId(),
        courseTitle,
        live.getTitle(),
        live.getStartAt(),
        recipients,
        live.getEndAt(),
        teacherName(live.getTeacherId()),
        blankToNull(live.getTitle()),
        subjectTitle);
  }

  private static String blankToNull(String value) {
    return value == null || value.isBlank() ? null : value.trim();
  }

  private int recipientCount(LiveClass live) {
    return eligibleStudentIds(live).size();
  }

  private List<UUID> eligibleStudentIds(LiveClass live) {
    if ("SELECTED".equalsIgnoreCase(blank(live.getStudentSelection(), "ALL"))) {
      return assigned.findByLiveClassId(live.getId()).stream().map(LiveClassStudent::getStudentUserId).toList();
    }
    try {
      List<UUID> ids = academic.recipients(live.getCourseId());
      if (ids == null) {
        return List.of();
      }
      return ids;
    } catch (RuntimeException ex) {
      return List.of();
    }
  }

  private boolean studentInBatch(UUID studentId, UUID batchId) {
    try {
      return academic.studentBatchIds(studentId).contains(batchId);
    } catch (RuntimeException ex) {
      return false;
    }
  }

  private String teacherName(UUID teacherId) {
    try {
      UserInfo teacher = identity.user(teacherId);
      if (teacher != null && teacher.fullName() != null && !teacher.fullName().isBlank()) {
        return teacher.fullName();
      }
    } catch (RuntimeException ignored) {
    }
    return "Teacher";
  }

  String effectiveStatus(LiveClass live) {
    String stored = blank(live.getStatus(), "").toUpperCase(Locale.ROOT);
    if ("CANCELLED".equals(stored)) {
      return "CANCELLED";
    }
    if ("ENDED".equals(stored)) {
      return "ENDED";
    }
    Instant now = Instant.now();
    if (live.getEndAt() != null && now.isAfter(live.getEndAt())) {
      return "ENDED";
    }
    if ("LIVE".equals(stored) || "PAUSED".equals(stored)) {
      return stored;
    }
    if (live.getStartAt() != null
        && live.getEndAt() != null
        && !now.isBefore(live.getStartAt())
        && !now.isAfter(live.getEndAt())) {
      return "LIVE";
    }
    return "SCHEDULED";
  }

  private LiveClass requireClass(UUID classId) {
    return classes.findById(classId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
  }

  private LiveClass requireHost(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireClass(classId);
    if (!(user.role().isAdmin() || user.id().equals(live.getTeacherId()))) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only the assigned teacher can manage this class");
    }
    return live;
  }

  private LiveClass requireAssignedTeacher(AuthenticatedUser user, UUID classId) {
    LiveClass live = requireClass(classId);
    if (!user.id().equals(live.getTeacherId())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only the selected teacher can start this class");
    }
    return live;
  }

  private String denyReason(AuthenticatedUser user, LiveClass live) {
    if ("SELECTED".equalsIgnoreCase(blank(live.getStudentSelection(), "ALL"))
        && assigned.findByLiveClassIdAndStudentUserId(live.getId(), user.id()).isEmpty()) {
      return "You are not assigned to this live class";
    }
    AccessInfo access = academic.access(live.getCourseId(), user.id(), user.role());
    return switch (access.state()) {
      case NOT_ENROLLED, NOT_ASSIGNED -> "Complete enrollment and payment to join this live class";
      case ENDED -> "Your course access has expired";
      case NOT_STARTED -> "This course has not started yet";
      default -> "You cannot join this live class";
    };
  }

  private void closeOpenAttendance(UUID classId, Instant endedAt) {
    for (LiveClassAttendance row : attendance.findByLiveClassIdOrderByJoinedAtAsc(classId)) {
      if (row.getLeftAt() != null) {
        continue;
      }
      row.setLeftAt(endedAt);
      row.setDurationSeconds(Math.max(0, Duration.between(row.getJoinedAt(), endedAt).getSeconds()));
      attendance.save(row);
    }
  }

  private MessageView messageView(LiveClassMessage row) {
    return new MessageView(
        row.getId(),
        row.getLiveClassId(),
        row.getStudentUserId(),
        row.getStudentName(),
        row.getParentMessageId(),
        row.getSenderType(),
        row.getBody(),
        row.isAnswered(),
        row.getCreatedAt());
  }

  private String cleanMessage(String body) {
    if (body == null || body.trim().isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Write a message");
    }
    String text = body.trim();
    if (text.length() > MESSAGE_MAX) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Message is too long");
    }
    return text;
  }

  private void throttle(UUID userId, UUID classId) {
    String key = userId + ":" + classId;
    long now = System.currentTimeMillis();
    Long previous = lastMessageAt.put(key, now);
    if (previous != null && now - previous < MESSAGE_COOLDOWN_MS) {
      throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "Wait a moment before sending another message");
    }
  }

  private static String blank(String value, String fallback) {
    return value == null || value.isBlank() ? fallback : value;
  }
}
