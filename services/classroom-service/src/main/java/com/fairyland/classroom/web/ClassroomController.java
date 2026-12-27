package com.fairyland.classroom.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.classroom.domain.Recording;
import com.fairyland.classroom.service.ClassroomService;
import com.fairyland.classroom.service.ClassroomService.ClassResponse;
import com.fairyland.classroom.service.ClassroomService.DownloadResponse;
import com.fairyland.classroom.service.ClassroomService.JoinResponse;
import com.fairyland.classroom.service.ClassroomService.RecordingResponse;
import com.fairyland.classroom.service.LiveClassroomService;
import com.fairyland.classroom.service.LiveClassroomService.AttendanceView;
import com.fairyland.classroom.service.LiveClassroomService.ClassCard;
import com.fairyland.classroom.service.LiveClassroomService.HubView;
import com.fairyland.classroom.service.LiveClassroomService.MessageView;
import com.fairyland.web.CurrentUsers;
import com.fairyland.web.FileResponses;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

@RestController
public class ClassroomController {
  private final ClassroomService classroom;
  private final LiveClassroomService live;

  @Autowired
  public ClassroomController(ClassroomService classroom, LiveClassroomService live) {
    this.classroom = classroom;
    this.live = live;
  }

  @GetMapping("/api/classes")
  public List<ClassResponse> classes(@RequestParam UUID subjectId, HttpServletRequest request) {
    return classroom.listClasses(CurrentUsers.require(request), subjectId);
  }

  @PostMapping("/api/classes")
  public ClassResponse schedule(@Valid @RequestBody ScheduleRequest body, HttpServletRequest request) {
    return classroom.schedule(
        CurrentUsers.require(request),
        body.subjectId(),
        body.title(),
        body.startAt(),
        body.endAt(),
        body.teacherId(),
        body.topic(),
        body.description(),
        body.className(),
        body.sectionName(),
        body.accessType(),
        body.recordingEnabled(),
        body.studentSelection(),
        body.studentIds(),
        body.courseId(),
        body.catalogSubjectId(),
        body.batchId(),
        body.chapterId());
  }

  @PutMapping("/api/classes/{id}")
  public ClassResponse update(@PathVariable UUID id, @Valid @RequestBody ScheduleRequest body, HttpServletRequest request) {
    return classroom.updateCatalogClass(
        CurrentUsers.require(request),
        id,
        body.title(),
        body.startAt(),
        body.endAt(),
        body.teacherId(),
        body.topic(),
        body.description(),
        body.courseId(),
        body.catalogSubjectId(),
        body.batchId(),
        body.subjectId(),
        body.chapterId(),
        body.accessType());
  }

  @GetMapping("/api/classes/hub")
  public HubView hub(HttpServletRequest request) {
    return live.hub(CurrentUsers.require(request));
  }

  @GetMapping("/api/classes/{id}/card")
  public ClassCard card(@PathVariable UUID id, HttpServletRequest request) {
    return live.detail(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/start")
  public ClassCard start(@PathVariable UUID id, HttpServletRequest request) {
    return live.start(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/pause")
  public ClassCard pause(@PathVariable UUID id, HttpServletRequest request) {
    return live.pause(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/resume")
  public ClassCard resume(@PathVariable UUID id, HttpServletRequest request) {
    return live.resume(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/end")
  public ClassCard end(@PathVariable UUID id, HttpServletRequest request) {
    return live.end(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/cancel")
  public ClassCard cancel(@PathVariable UUID id, HttpServletRequest request) {
    return live.cancel(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/leave")
  public void leave(@PathVariable UUID id, HttpServletRequest request) {
    live.markLeft(CurrentUsers.require(request), id);
  }

  @PatchMapping("/api/classes/{id}/chat")
  public ClassCard chatEnabled(@PathVariable UUID id, @RequestParam boolean enabled, HttpServletRequest request) {
    return live.setChat(CurrentUsers.require(request), id, enabled);
  }

  @PostMapping("/api/classes/{id}/token")
  public JoinResponse join(@PathVariable UUID id, HttpServletRequest request) {
    return classroom.join(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/classes/{id}/messages")
  public List<MessageView> messages(@PathVariable UUID id, HttpServletRequest request) {
    return live.myMessages(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/classes/{id}/messages/my")
  public List<MessageView> myMessages(@PathVariable UUID id, HttpServletRequest request) {
    return live.myMessages(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/classes/{id}/messages/unanswered")
  public List<MessageView> unanswered(@PathVariable UUID id, HttpServletRequest request) {
    return live.unanswered(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/classes/{id}/messages")
  public MessageView sendMessage(@PathVariable UUID id, @Valid @RequestBody ChatRequest body, HttpServletRequest request) {
    return live.sendStudentMessage(CurrentUsers.require(request), id, body.message());
  }

  @PostMapping("/api/classes/{id}/messages/{messageId}/reply")
  public MessageView reply(
      @PathVariable UUID id,
      @PathVariable UUID messageId,
      @Valid @RequestBody ChatRequest body,
      HttpServletRequest request) {
    return live.reply(CurrentUsers.require(request), id, messageId, body.message());
  }

  @PatchMapping("/api/classes/{id}/messages/{messageId}/status")
  public MessageView messageStatus(
      @PathVariable UUID id,
      @PathVariable UUID messageId,
      @RequestParam boolean answered,
      HttpServletRequest request) {
    return live.markAnswered(CurrentUsers.require(request), id, messageId, answered);
  }

  @GetMapping("/api/classes/{id}/attendance")
  public List<AttendanceView> attendance(@PathVariable UUID id, HttpServletRequest request) {
    return live.attendance(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/recordings")
  public List<RecordingResponse> recordings(@RequestParam UUID subjectId, HttpServletRequest request) {
    return classroom.listRecordings(CurrentUsers.require(request), subjectId);
  }

  @PostMapping("/api/recordings")
  public RecordingResponse upload(
      @RequestParam UUID subjectId,
      @RequestParam(required = false) String title,
      @RequestParam(required = false) UUID classId,
      @RequestParam("file") MultipartFile file,
      HttpServletRequest request) {
    return classroom.upload(CurrentUsers.require(request), subjectId, title, classId, file);
  }

  @GetMapping("/api/recordings/{id}/file")
  public ResponseEntity<StreamingResponseBody> file(@PathVariable UUID id, HttpServletRequest request) {
    Recording recording = classroom.open(CurrentUsers.require(request), id);
    return FileResponses.attachment(recording.getFileName(), recording.getContentType(), recording.getSizeBytes(), classroom.stream(recording));
  }

  @GetMapping("/api/me/downloads")
  public List<DownloadResponse> downloads(HttpServletRequest request) {
    return classroom.myDownloads(CurrentUsers.require(request));
  }

  public record ScheduleRequest(
      UUID subjectId,
      @NotBlank String title,
      @NotNull Instant startAt,
      @NotNull Instant endAt,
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
      UUID chapterId) {}

  public record ChatRequest(@NotBlank String message) {}
}
