package com.fairyland.classroom.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.classroom.domain.DownloadLog;
import com.fairyland.classroom.domain.LiveClass;
import com.fairyland.classroom.domain.Recording;
import com.fairyland.classroom.repo.DownloadLogRepository;
import com.fairyland.classroom.repo.LiveClassRepository;
import com.fairyland.classroom.repo.RecordingRepository;
import com.fairyland.classroom.repo.StoredFileRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.LiveClassScheduleInfo;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.events.DomainEvents.ClassNoticeEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StoredFile;
import com.fairyland.common.storage.StoredObject;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import javax.crypto.SecretKey;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class ClassroomService {
  private final LiveClassRepository classes;
  private final RecordingRepository recordings;
  private final DownloadLogRepository downloads;
  private final StoredFileRepository storedFiles;
  private final AcademicClient academic;
  private final EventPublisher events;
  private final ObjectStorage storage;
  private final FairylandProperties properties;
  private final LiveClassroomService liveClassroom;

  @Autowired
  public ClassroomService(
      LiveClassRepository classes,
      RecordingRepository recordings,
      DownloadLogRepository downloads,
      StoredFileRepository storedFiles,
      AcademicClient academic,
      EventPublisher events,
      ObjectStorage storage,
      FairylandProperties properties,
      LiveClassroomService liveClassroom) {
    this.classes = classes;
    this.recordings = recordings;
    this.downloads = downloads;
    this.storedFiles = storedFiles;
    this.academic = academic;
    this.events = events;
    this.storage = storage;
    this.properties = properties;
    this.liveClassroom = liveClassroom;
  }

  public record ClassResponse(UUID id, UUID courseId, UUID subjectId, String title, Instant startAt, Instant endAt, UUID teacherId) {}

  public record JoinResponse(
      String token,
      String url,
      String room,
      String identity,
      UUID teacherId,
      String role,
      boolean canPublish,
      String title,
      String topic,
      boolean chatEnabled) {}

  public record RecordingResponse(
      UUID id,
      UUID courseId,
      UUID subjectId,
      UUID classId,
      String title,
      String fileName,
      String contentType,
      long sizeBytes,
      String bucket,
      String s3Location,
      Instant createdAt) {}

  public record DownloadResponse(UUID recordingId, String title, Instant downloadedAt) {}

  public List<ClassResponse> listClasses(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireCoachingAccess(user);
    SubjectInfo subject = visibleSubject(user, subjectId);
    return classes.findBySubjectIdOrderByStartAtAsc(subject.id()).stream().map(ClassroomService::toClass).toList();
  }

  @Transactional
  public ClassResponse schedule(
      AuthenticatedUser user,
      UUID subjectId,
      String title,
      Instant startAt,
      Instant endAt,
      UUID teacherId,
      String topic,
      String description,
      String className,
      String sectionName,
      String accessType,
      Boolean recordingEnabled,
      String studentSelection,
      List<UUID> studentIds) {
    return schedule(
        user,
        subjectId,
        title,
        startAt,
        endAt,
        teacherId,
        topic,
        description,
        className,
        sectionName,
        accessType,
        recordingEnabled,
        studentSelection,
        studentIds,
        null,
        null,
        null,
        null);
  }

  @Transactional
  public ClassResponse schedule(
      AuthenticatedUser user,
      UUID subjectId,
      String title,
      Instant startAt,
      Instant endAt,
      UUID teacherId,
      String topic,
      String description,
      String className,
      String sectionName,
      String accessType,
      Boolean recordingEnabled,
      String studentSelection,
      List<UUID> studentIds,
      UUID courseId,
      UUID catalogSubjectId,
      UUID batchId,
      UUID chapterId) {
    if (courseId != null || catalogSubjectId != null) {
      return scheduleCatalogClass(
          user, title, startAt, endAt, teacherId, topic, description, accessType, recordingEnabled,
          studentSelection, studentIds, courseId, catalogSubjectId, subjectId, chapterId, null);
    }
    if (subjectId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course, subject, and teacher");
    }
    SubjectInfo subject = academic.schedulingSubject(subjectId, user.id());
    if (!endAt.isAfter(startAt)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Class end must be after the start");
    }
    Instant windowStart = subject.courseStart();
    Instant windowEnd = subject.courseEnd();
    boolean enforceWindow = windowStart != null
        && windowEnd != null
        && windowEnd.isAfter(Instant.now());
    if (enforceWindow && (startAt.isBefore(windowStart) || endAt.isAfter(windowEnd))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Class time must sit inside the course start and end");
    }
    UUID host = user.role() == Role.TEACHER ? user.id() : teacherId;
    if (host == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the teacher who will host");
    }
    AccessInfo hostAccess = academic.access(subject.courseId(), host, Role.TEACHER);
    if (hostAccess.state() != AccessState.ACTIVE && !user.role().isAdmin()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That teacher is not assigned to this course");
    }
    if (user.role() == Role.TEACHER && !user.id().equals(host)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only schedule your own class");
    }
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot schedule a class");
    }
    LiveClass live = new LiveClass();
    live.setCourseId(subject.courseId());
    live.setSubjectId(subject.id());
    live.setTitle(title.trim());
    live.setStartAt(startAt);
    live.setEndAt(endAt);
    live.setTeacherId(host);
    live.setTopic(blankToNull(topic));
    live.setDescription(blankToNull(description));
    live.setClassName(blankToNull(className));
    live.setSectionName(blankToNull(sectionName));
    live.setAccessType(accessType == null || accessType.isBlank() ? "PAID" : accessType.trim().toUpperCase());
    live.setRecordingEnabled(Boolean.TRUE.equals(recordingEnabled));
    live.setStudentSelection(studentSelection == null || studentSelection.isBlank() ? "ALL" : studentSelection.trim().toUpperCase());
    live.setStatus("SCHEDULED");
    live.setChatEnabled(true);
    classes.save(live);
    liveClassroom.allocate(live, studentIds);
    events.publish("class.scheduled", new ClassNoticeEvent(
        live.getId(), subject.courseId(), subject.courseTitle(), live.getTitle(), live.getStartAt(), academic.recipients(subject.courseId())));
    return toClass(live);
  }

  @Transactional
  public ClassResponse updateCatalogClass(
      AuthenticatedUser user,
      UUID classId,
      String title,
      Instant startAt,
      Instant endAt,
      UUID teacherId,
      String topic,
      String description,
      UUID courseId,
      UUID catalogSubjectId,
      UUID batchId,
      UUID subjectId,
      UUID chapterId,
      String accessType) {
    LiveClass live = classes.findById(classId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
    String status = live.getStatus() == null ? "SCHEDULED" : live.getStatus().toUpperCase();
    if (!"SCHEDULED".equals(status)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only a scheduled class can be edited");
    }
    if (!(user.role().isAdmin() || user.id().equals(live.getTeacherId()))) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only the assigned teacher can manage this class");
    }
    UUID host = user.role() == Role.TEACHER ? user.id() : (teacherId == null ? live.getTeacherId() : teacherId);
    scheduleCatalogClass(
        user,
        title,
        startAt,
        endAt,
        host,
        topic,
        description,
        accessType == null || accessType.isBlank() ? live.getAccessType() : accessType,
        live.getRecordingEnabled(),
        live.getStudentSelection(),
        List.of(),
        courseId == null ? live.getCourseId() : courseId,
        catalogSubjectId == null ? live.getCatalogSubjectId() : catalogSubjectId,
        subjectId == null ? live.getSubjectId() : subjectId,
        chapterId == null ? live.getChapterId() : chapterId,
        live);
    return toClass(live);
  }

  private ClassResponse scheduleCatalogClass(
      AuthenticatedUser user,
      String title,
      Instant startAt,
      Instant endAt,
      UUID teacherId,
      String topic,
      String description,
      String accessType,
      Boolean recordingEnabled,
      String studentSelection,
      List<UUID> studentIds,
      UUID courseId,
      UUID catalogSubjectId,
      UUID subjectId,
      UUID chapterId,
      LiveClass existing) {
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot schedule a class");
    }
    if ((title == null || title.isBlank()) && chapterId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a chapter title");
    }
    if (startAt == null || endAt == null || !endAt.isAfter(startAt)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Class end must be after the start");
    }
    if (courseId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course for this live class");
    }
    if (catalogSubjectId == null && subjectId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a subject for this live class");
    }
    if (chapterId == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a chapter for this live class");
    }
    UUID host = user.role() == Role.TEACHER ? user.id() : teacherId;
    if (host == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the teacher who will conduct this class");
    }
    LiveClassScheduleInfo plan = academic.liveClassSchedule(courseId, catalogSubjectId, subjectId, chapterId, host, user.id());
    Instant windowStart = plan.courseStart();
    Instant windowEnd = plan.courseEnd();
    boolean enforceWindow = windowStart != null && windowEnd != null && windowEnd.isAfter(Instant.now());
    if (enforceWindow && (startAt.isBefore(windowStart) || endAt.isAfter(windowEnd))) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Class time must sit inside the course start and end");
    }
    UUID excludeId = existing == null ? null : existing.getId();
    if (!classes.findTeacherConflicts(plan.teacherId(), startAt, endAt, excludeId).isEmpty()) {
      throw new ApiException(HttpStatus.CONFLICT, "That teacher already has a live class at this time");
    }
    LiveClass live = existing == null ? new LiveClass() : existing;
    live.setCourseId(plan.courseId());
    live.setSubjectId(plan.courseSubjectId());
    live.setCatalogSubjectId(plan.catalogSubjectId());
    live.setBatchId(null);
    live.setChapterId(plan.chapterId());
    String chapterTitle = plan.chapterTitle();
    live.setTitle(chapterTitle == null || chapterTitle.isBlank()
        ? (title == null ? "Live class" : title.trim())
        : chapterTitle.trim());
    live.setStartAt(startAt);
    live.setEndAt(endAt);
    live.setTeacherId(plan.teacherId());
    live.setTopic(blankToNull(topic));
    live.setDescription(blankToNull(description));
    live.setClassName(plan.courseTitle());
    live.setSectionName(plan.catalogSubjectTitle());
    live.setAccessType(accessType == null || accessType.isBlank() ? "PAID" : accessType.trim().toUpperCase());
    live.setRecordingEnabled(Boolean.TRUE.equals(recordingEnabled));
    live.setStudentSelection(studentSelection == null || studentSelection.isBlank() ? "ALL" : studentSelection.trim().toUpperCase());
    if (existing == null) {
      live.setStatus("SCHEDULED");
      live.setChatEnabled(true);
    }
    classes.save(live);
    if (existing == null) {
      liveClassroom.allocate(live, studentIds);
      events.publish("class.scheduled", new ClassNoticeEvent(
          live.getId(), plan.courseId(), plan.courseTitle(), live.getTitle(), live.getStartAt(), liveClassroom.noticeRecipients(live)));
    }
    return toClass(live);
  }

  public JoinResponse join(AuthenticatedUser user, UUID classId) {
    LiveClass live = classes.findById(classId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
    liveClassroom.assertCanJoin(user, live);
    liveClassroom.markJoined(user, live);
    boolean publish = user.id().equals(live.getTeacherId());
    String room = "class-" + live.getId();
    String identity = user.id().toString();
    boolean chat = live.getChatEnabled() == null || live.getChatEnabled();
    return new JoinResponse(
        token(identity, user.fullName(), room, publish, !publish),
        properties.getLivekitPublicUrl(),
        room,
        identity,
        live.getTeacherId(),
        user.role().name(),
        publish,
        live.getTitle(),
        live.getTopic(),
        chat);
  }

  public List<RecordingResponse> listRecordings(AuthenticatedUser user, UUID subjectId) {
    SubjectInfo subject = visibleSubject(user, subjectId);
    return recordings.findBySubjectIdOrderByCreatedAtDesc(subject.id()).stream().map(ClassroomService::toRecording).toList();
  }

  @Transactional
  public RecordingResponse upload(AuthenticatedUser user, UUID subjectId, String title, UUID classId, MultipartFile file) {
    SubjectInfo subject = academic.subject(subjectId);
    AccessInfo access = academic.access(subject.courseId(), user.id(), user.role());
    if (!(user.role().isAdmin() || (user.role() == Role.TEACHER && access.state() == AccessState.ACTIVE))) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot upload a class recording");
    }
    if (file == null || file.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a recording");
    }
    String filename = safe(file.getOriginalFilename());
    String contentType = file.getContentType() == null ? "application/octet-stream" : file.getContentType();
    String key = "courses/" + subject.courseId() + "/subjects/" + subjectId + "/recordings/" + UUID.randomUUID() + "-" + filename;
    StoredObject stored;
    try (InputStream input = file.getInputStream()) {
      stored = storage.put(key, input, file.getSize(), contentType);
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the recording");
    }
    StoredFile catalog = new StoredFile();
    catalog.setBucket(stored.bucket());
    catalog.setObjectKey(stored.objectKey());
    catalog.setS3Location(stored.s3Location());
    catalog.setFileName(filename);
    catalog.setContentType(contentType);
    catalog.setSizeBytes(file.getSize());
    catalog.setUploadedBy(user.id());
    catalog.setKind("RECORDING");
    catalog = storedFiles.save(catalog);
    Recording recording = new Recording();
    recording.setCourseId(subject.courseId());
    recording.setSubjectId(subjectId);
    recording.setClassId(classId);
    recording.setTitle(title == null || title.isBlank() ? filename : title.trim());
    recording.setFileName(filename);
    recording.setObjectKey(stored.objectKey());
    recording.setBucket(stored.bucket());
    recording.setS3Location(stored.s3Location());
    recording.setStoredFileId(catalog.getId());
    recording.setContentType(contentType);
    recording.setSizeBytes(file.getSize());
    recording.setUploadedBy(user.id());
    return toRecording(recordings.save(recording));
  }

  @Transactional
  public Recording open(AuthenticatedUser user, UUID id) {
    Recording recording = recordings.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Recording not found"));
    AccessInfo access = academic.access(recording.getCourseId(), user.id(), user.role());
    boolean staff = user.role().isAdmin() || (user.role() == Role.TEACHER && access.state() == AccessState.ACTIVE);
    if (!staff && access.state() != AccessState.ACTIVE) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Downloads open only while the course is running");
    }
    DownloadLog log = new DownloadLog();
    log.setRecordingId(recording.getId());
    log.setUserId(user.id());
    log.setTitle(recording.getTitle());
    downloads.save(log);
    return recording;
  }

  public InputStream stream(Recording recording) {
    return storage.get(recording.getObjectKey());
  }

  public List<DownloadResponse> myDownloads(AuthenticatedUser user) {
    return downloads.findByUserIdOrderByDownloadedAtDesc(user.id()).stream()
        .map(row -> new DownloadResponse(row.getRecordingId(), row.getTitle(), row.getDownloadedAt()))
        .toList();
  }

  @Scheduled(fixedDelay = 60000)
  @Transactional
  public void remind() {
    Instant now = Instant.now();
    List<LiveClass> due = classes.findByReminderSentFalseAndStartAtBetween(now, now.plus(15, ChronoUnit.MINUTES));
    for (LiveClass live : due) {
      live.setReminderSent(true);
      classes.save(live);
      SubjectInfo subject = academic.subject(live.getSubjectId());
      events.publish("class.reminder", new ClassNoticeEvent(
          live.getId(), live.getCourseId(), subject.courseTitle(), live.getTitle(), live.getStartAt(), academic.recipients(live.getCourseId())));
    }
  }

  private SubjectInfo visibleSubject(AuthenticatedUser user, UUID subjectId) {
    SubjectInfo subject = academic.subject(subjectId);
    AccessInfo access = academic.access(subject.courseId(), user.id(), user.role());
    boolean allowed = user.role().isAdmin()
        || (user.role() == Role.TEACHER && access.state() == AccessState.ACTIVE)
        || access.state().enrolled();
    if (!allowed) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Buy this course to see its classes");
    }
    return subject;
  }

  private String token(String identity, String name, String room, boolean canPublish, boolean hidden) {
    byte[] secret = properties.getLivekitApiSecret().getBytes(StandardCharsets.UTF_8);
    if (secret.length < 32) {
      throw new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "LiveKit secret is too short");
    }
    SecretKey key = Keys.hmacShaKeyFor(secret);
    Instant now = Instant.now();
    Map<String, Object> video = Map.of(
        "roomJoin", true,
        "room", room,
        "canPublish", canPublish,
        "canSubscribe", true,
        "canPublishData", false,
        "hidden", hidden,
        "canPublishSources", canPublish ? List.of("camera", "microphone", "screen_share") : List.of());
    return Jwts.builder()
        .issuer(properties.getLivekitApiKey())
        .subject(identity)
        .claim("name", name == null ? identity : name)
        .claim("video", video)
        .notBefore(Date.from(now.minusSeconds(10)))
        .expiration(Date.from(now.plus(6, ChronoUnit.HOURS)))
        .signWith(key)
        .compact();
  }

  private static String blankToNull(String value) {
    return value == null || value.isBlank() ? null : value.trim();
  }

  private static ClassResponse toClass(LiveClass live) {
    return new ClassResponse(live.getId(), live.getCourseId(), live.getSubjectId(), live.getTitle(), live.getStartAt(), live.getEndAt(), live.getTeacherId());
  }

  private static RecordingResponse toRecording(Recording recording) {
    return new RecordingResponse(
        recording.getId(),
        recording.getCourseId(),
        recording.getSubjectId(),
        recording.getClassId(),
        recording.getTitle(),
        recording.getFileName(),
        recording.getContentType(),
        recording.getSizeBytes(),
        recording.getBucket(),
        recording.getS3Location(),
        recording.getCreatedAt());
  }

  private static String safe(String original) {
    String name = (original == null || original.isBlank()) ? "class.mp4" : Path.of(original).getFileName().toString();
    name = name.replaceAll("[^A-Za-z0-9._-]", "_");
    return name.isBlank() ? "class.mp4" : name;
  }
}
