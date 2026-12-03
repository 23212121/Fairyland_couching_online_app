package com.fairyland.academic.web;

import com.fairyland.academic.domain.ClassScheduleHistory;
import com.fairyland.academic.dto.AssignmentDtos.AssignRequest;
import com.fairyland.academic.dto.AssignmentDtos.AssignResult;
import com.fairyland.academic.dto.AssignmentDtos.AssignmentRequestView;
import com.fairyland.academic.dto.AssignmentDtos.AvailableClassRow;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceDetail;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceRow;
import com.fairyland.academic.dto.AssignmentDtos.PerformanceUpdate;
import com.fairyland.academic.dto.AssignmentDtos.RequestAssignBody;
import com.fairyland.academic.dto.AssignmentDtos.RescheduleRequest;
import com.fairyland.academic.dto.AssignmentDtos.ReviewRequestBody;
import com.fairyland.academic.dto.AssignmentDtos.SettingsUpdate;
import com.fairyland.academic.dto.AssignmentDtos.SettingsView;
import com.fairyland.academic.dto.AssignmentDtos.TimetableView;
import com.fairyland.academic.service.TeacherAssignmentService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/assignments")
public class TeacherAssignmentController {
  private final TeacherAssignmentService assignments;

  @Autowired
  public TeacherAssignmentController(TeacherAssignmentService assignments) {
    this.assignments = assignments;
  }

  @GetMapping("/timetable")
  public TimetableView timetable(
      @RequestParam(required = false) String className,
      @RequestParam(required = false) String teacherId,
      HttpServletRequest request) {
    return assignments.timetable(CurrentUsers.require(request), className, teacherId);
  }

  @PostMapping
  public AssignResult assign(@Valid @RequestBody AssignRequest body, HttpServletRequest request) {
    return assignments.assign(CurrentUsers.require(request), body);
  }

  @PostMapping("/{id}/reschedule")
  public AssignResult reschedule(
      @PathVariable UUID id, @Valid @RequestBody RescheduleRequest body, HttpServletRequest request) {
    return assignments.reschedule(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void remove(@PathVariable UUID id, HttpServletRequest request) {
    assignments.remove(CurrentUsers.require(request), id);
  }

  @GetMapping("/{id}/history")
  public List<ClassScheduleHistory> history(@PathVariable UUID id, HttpServletRequest request) {
    return assignments.historyFor(CurrentUsers.require(request), id);
  }

  @GetMapping("/available")
  public List<AvailableClassRow> available(HttpServletRequest request) {
    return assignments.availableClasses(CurrentUsers.require(request));
  }

  @PostMapping("/available/request")
  public AssignmentRequestView request(@Valid @RequestBody RequestAssignBody body, HttpServletRequest request) {
    return assignments.requestAssignment(CurrentUsers.require(request), body);
  }

  @GetMapping("/requests")
  public List<AssignmentRequestView> requests(HttpServletRequest request) {
    return assignments.listRequests(CurrentUsers.require(request));
  }

  @PostMapping("/requests/{id}/review")
  public AssignmentRequestView review(
      @PathVariable UUID id, @Valid @RequestBody ReviewRequestBody body, HttpServletRequest request) {
    return assignments.reviewRequest(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/settings")
  public SettingsView settings() {
    return assignments.settings();
  }

  @PutMapping("/settings")
  public SettingsView updateSettings(@RequestBody SettingsUpdate body, HttpServletRequest request) {
    return assignments.updateSettings(CurrentUsers.require(request), body);
  }

  @GetMapping("/performance")
  public List<PerformanceRow> performance(HttpServletRequest request) {
    return assignments.performance(CurrentUsers.require(request));
  }

  @GetMapping("/performance/{studentId}")
  public PerformanceDetail performanceDetail(
      @PathVariable UUID studentId, @RequestParam(required = false) String subject, HttpServletRequest request) {
    return assignments.performanceDetail(CurrentUsers.require(request), studentId, subject);
  }

  @PutMapping("/performance")
  public PerformanceRow updatePerformance(@Valid @RequestBody PerformanceUpdate body, HttpServletRequest request) {
    return assignments.updatePerformance(CurrentUsers.require(request), body);
  }
}
