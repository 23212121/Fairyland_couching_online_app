package com.fairyland.academic.web;

import com.fairyland.academic.dto.SchoolOpsDtos.EventRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.EventView;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkGradeRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkSubmitRequest;
import com.fairyland.academic.dto.SchoolOpsDtos.HomeworkView;
import com.fairyland.academic.dto.SchoolOpsDtos.SubmissionView;
import com.fairyland.academic.service.SchoolOpsService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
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
@RequestMapping("/api/school/ops")
public class SchoolOpsController {
  private final SchoolOpsService ops;

  public SchoolOpsController(SchoolOpsService ops) {
    this.ops = ops;
  }

  @GetMapping("/homework")
  public List<HomeworkView> homework(HttpServletRequest request) {
    return ops.listHomework(CurrentUsers.require(request));
  }

  @PostMapping("/homework")
  @ResponseStatus(HttpStatus.CREATED)
  public HomeworkView createHomework(@Valid @RequestBody HomeworkRequest body, HttpServletRequest request) {
    return ops.createHomework(CurrentUsers.require(request), body);
  }

  @PostMapping("/homework/{id}/submit")
  public HomeworkView submit(
      @PathVariable UUID id, @Valid @RequestBody HomeworkSubmitRequest body, HttpServletRequest request) {
    return ops.submitHomework(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/homework/{id}/submissions")
  public List<SubmissionView> submissions(@PathVariable UUID id, HttpServletRequest request) {
    return ops.homeworkSubmissions(CurrentUsers.require(request), id);
  }

  @PostMapping("/homework/{id}/students/{studentUserId}/grade")
  public SubmissionView grade(
      @PathVariable UUID id,
      @PathVariable UUID studentUserId,
      @Valid @RequestBody HomeworkGradeRequest body,
      HttpServletRequest request) {
    return ops.gradeHomework(CurrentUsers.require(request), id, studentUserId, body);
  }

  @PostMapping("/homework/{id}/close")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void closeHomework(@PathVariable UUID id, HttpServletRequest request) {
    ops.closeHomework(CurrentUsers.require(request), id);
  }

  @GetMapping("/events")
  public List<EventView> events(
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
      HttpServletRequest request) {
    return ops.listEvents(CurrentUsers.require(request), from, to);
  }

  @PostMapping("/events")
  @ResponseStatus(HttpStatus.CREATED)
  public EventView createEvent(@Valid @RequestBody EventRequest body, HttpServletRequest request) {
    return ops.createEvent(CurrentUsers.require(request), body);
  }

  @DeleteMapping("/events/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteEvent(@PathVariable UUID id, HttpServletRequest request) {
    ops.deleteEvent(CurrentUsers.require(request), id);
  }
}
