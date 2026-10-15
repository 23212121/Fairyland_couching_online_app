package com.fairyland.classroom.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.classroom.domain.Recording;
import com.fairyland.classroom.service.ClassroomService;
import com.fairyland.classroom.service.ClassroomService.ClassResponse;
import com.fairyland.classroom.service.ClassroomService.DownloadResponse;
import com.fairyland.classroom.service.ClassroomService.JoinResponse;
import com.fairyland.classroom.service.ClassroomService.RecordingResponse;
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
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

@RestController
public class ClassroomController {
  private final ClassroomService classroom;

  @Autowired
  public ClassroomController(ClassroomService classroom) {
    this.classroom = classroom;
  }

  @GetMapping("/api/classes")
  public List<ClassResponse> classes(@RequestParam UUID subjectId, HttpServletRequest request) {
    return classroom.listClasses(CurrentUsers.require(request), subjectId);
  }

  @PostMapping("/api/classes")
  public ClassResponse schedule(@Valid @RequestBody ScheduleRequest body, HttpServletRequest request) {
    return classroom.schedule(CurrentUsers.require(request), body.subjectId(), body.title(), body.startAt(), body.endAt(), body.teacherId());
  }

  @PostMapping("/api/classes/{id}/token")
  public JoinResponse join(@PathVariable UUID id, HttpServletRequest request) {
    return classroom.join(CurrentUsers.require(request), id);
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
      @NotNull UUID subjectId,
      @NotBlank String title,
      @NotNull Instant startAt,
      @NotNull Instant endAt,
      UUID teacherId) {}
}
