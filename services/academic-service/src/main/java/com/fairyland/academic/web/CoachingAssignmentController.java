package com.fairyland.academic.web;

import com.fairyland.academic.dto.CoachingAssignmentDtos.AssignmentView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.CreateRequest;
import com.fairyland.academic.dto.CoachingAssignmentDtos.GradeRequest;
import com.fairyland.academic.dto.CoachingAssignmentDtos.ResultView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.StudentHome;
import com.fairyland.academic.dto.CoachingAssignmentDtos.PdfUrlResponse;
import com.fairyland.academic.dto.CoachingAssignmentDtos.SubmissionView;
import com.fairyland.academic.dto.CoachingAssignmentDtos.SubmitRequest;
import com.fairyland.academic.service.CoachingAssignmentService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/coaching/assignments")
public class CoachingAssignmentController {
  private final CoachingAssignmentService assignments;

  public CoachingAssignmentController(CoachingAssignmentService assignments) {
    this.assignments = assignments;
  }

  @GetMapping
  public List<AssignmentView> list(HttpServletRequest request) {
    return assignments.list(CurrentUsers.require(request));
  }

  @GetMapping("/home")
  public StudentHome home(HttpServletRequest request) {
    return assignments.studentHome(CurrentUsers.require(request));
  }

  @GetMapping("/submissions")
  public List<SubmissionView> allSubmissions(
      @RequestParam(required = false) UUID assignmentId, HttpServletRequest request) {
    return assignments.submissions(CurrentUsers.require(request), assignmentId);
  }

  @GetMapping("/results")
  public List<ResultView> results(HttpServletRequest request) {
    return assignments.results(CurrentUsers.require(request));
  }

  @GetMapping("/{id}")
  public AssignmentView detail(@PathVariable UUID id, HttpServletRequest request) {
    return assignments.detail(CurrentUsers.require(request), id);
  }

  @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
  @ResponseStatus(HttpStatus.CREATED)
  public AssignmentView create(@Valid @RequestBody CreateRequest body, HttpServletRequest request) {
    return assignments.create(CurrentUsers.require(request), body);
  }

  @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
  @ResponseStatus(HttpStatus.CREATED)
  public AssignmentView createWithQuestionPdf(
      @RequestParam String title,
      @RequestParam(required = false) String instructions,
      @RequestParam(required = false) UUID classId,
      @RequestParam(required = false) UUID sectionId,
      @RequestParam(required = false) UUID subjectId,
      @RequestParam(required = false) UUID courseId,
      @RequestParam(required = false) UUID catalogSubjectId,
      @RequestParam(required = false) UUID chapterId,
      @RequestParam(required = false) UUID teacherId,
      @RequestParam(required = false) Integer maxMarks,
      @RequestParam(required = false) Integer passMarks,
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) Instant dueAt,
      @RequestPart("questionPdf") MultipartFile questionPdf,
      @RequestPart(value = "thumbnail", required = false) MultipartFile thumbnail,
      HttpServletRequest request) {
    CreateRequest body = new CreateRequest(
        title,
        instructions,
        classId,
        sectionId,
        subjectId,
        teacherId,
        maxMarks,
        passMarks,
        dueAt,
        courseId,
        catalogSubjectId,
        chapterId);
    return assignments.createWithQuestionPdf(CurrentUsers.require(request), body, questionPdf, thumbnail);
  }

  @PostMapping("/{id}/publish")
  public AssignmentView publish(@PathVariable UUID id, HttpServletRequest request) {
    return assignments.publish(CurrentUsers.require(request), id);
  }

  @PostMapping(value = "/{id}/submit", consumes = MediaType.APPLICATION_JSON_VALUE)
  public AssignmentView submit(
      @PathVariable UUID id, @Valid @RequestBody SubmitRequest body, HttpServletRequest request) {
    return assignments.submit(CurrentUsers.require(request), id, body);
  }

  @PostMapping(value = "/{id}/submit", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
  public AssignmentView submitAnswerPdf(
      @PathVariable UUID id, @RequestPart("answerPdf") MultipartFile answerPdf, HttpServletRequest request) {
    return assignments.submitAnswerPdf(CurrentUsers.require(request), id, answerPdf);
  }

  @GetMapping("/{id}/question-pdf-url")
  public PdfUrlResponse questionPdfUrl(@PathVariable UUID id, HttpServletRequest request) {
    return assignments.questionPdfUrl(CurrentUsers.require(request), id);
  }

  @GetMapping("/{id}/answer-pdf-url")
  public PdfUrlResponse answerPdfUrl(
      @PathVariable UUID id,
      @RequestParam(required = false) UUID studentUserId,
      HttpServletRequest request) {
    return assignments.answerPdfUrl(CurrentUsers.require(request), id, studentUserId);
  }

  @GetMapping("/{id}/submissions")
  public List<SubmissionView> submissions(@PathVariable UUID id, HttpServletRequest request) {
    return assignments.submissions(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/students/{studentUserId}/grade")
  public SubmissionView grade(
      @PathVariable UUID id,
      @PathVariable UUID studentUserId,
      @Valid @RequestBody GradeRequest body,
      HttpServletRequest request) {
    return assignments.grade(CurrentUsers.require(request), id, studentUserId, body);
  }
}
