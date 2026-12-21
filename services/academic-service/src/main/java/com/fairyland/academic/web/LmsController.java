package com.fairyland.academic.web;

import com.fairyland.academic.dto.LmsDtos.AssignmentMembersRequest;
import com.fairyland.academic.dto.LmsDtos.ContentLibraryItemView;
import com.fairyland.academic.dto.LmsDtos.ContentPlayUrlResponse;
import com.fairyland.academic.dto.LmsDtos.LearningAssignmentView;
import com.fairyland.academic.dto.LmsDtos.LearningPlanDetailView;
import com.fairyland.academic.dto.LmsDtos.LearningPlanView;
import com.fairyland.academic.dto.LmsDtos.ProgressUpsertRequest;
import com.fairyland.academic.dto.LmsDtos.ReplacePlanItemsRequest;
import com.fairyland.academic.dto.LmsDtos.StudentAssignmentView;
import com.fairyland.academic.dto.LmsDtos.UpdateContentLibraryRequest;
import com.fairyland.academic.dto.LmsDtos.UpsertAssignmentRequest;
import com.fairyland.academic.dto.LmsDtos.UpsertLearningPlanRequest;
import com.fairyland.academic.service.ContentLibraryService;
import com.fairyland.academic.service.LmsService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class LmsController {
  private final ContentLibraryService library;
  private final LmsService lms;

  public LmsController(ContentLibraryService library, LmsService lms) {
    this.library = library;
    this.lms = lms;
  }

  @GetMapping("/api/lms/content-library")
  public List<ContentLibraryItemView> listLibrary(@RequestParam(required = false) String status) {
    return library.list(status);
  }

  @PatchMapping("/api/lms/content-library/{id}")
  public ContentLibraryItemView updateLibrary(
      @PathVariable UUID id, @RequestBody UpdateContentLibraryRequest body, HttpServletRequest request) {
    return library.update(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/api/lms/content-library/{id}/play-url")
  public ContentPlayUrlResponse libraryPlayUrl(@PathVariable UUID id, HttpServletRequest request) {
    return library.playUrl(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/lms/plans")
  public List<LearningPlanView> listPlans() {
    return lms.listPlans();
  }

  @PostMapping("/api/lms/plans")
  public LearningPlanDetailView createPlan(@Valid @RequestBody UpsertLearningPlanRequest body, HttpServletRequest request) {
    return lms.createPlan(CurrentUsers.require(request), body);
  }

  @GetMapping("/api/lms/plans/{id}")
  public LearningPlanDetailView planDetail(@PathVariable UUID id) {
    return lms.planDetail(id);
  }

  @PutMapping("/api/lms/plans/{id}/items")
  public LearningPlanDetailView replacePlanItems(
      @PathVariable UUID id, @Valid @RequestBody ReplacePlanItemsRequest body, HttpServletRequest request) {
    return lms.replaceItems(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/api/lms/plans/{id}/publish")
  public LearningPlanDetailView publishPlan(@PathVariable UUID id, HttpServletRequest request) {
    return lms.publishPlan(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/lms/assignments")
  public List<LearningAssignmentView> listAssignments() {
    return lms.listAssignments();
  }

  @PostMapping("/api/lms/assignments")
  public LearningAssignmentView createAssignment(
      @Valid @RequestBody UpsertAssignmentRequest body, HttpServletRequest request) {
    return lms.createAssignment(CurrentUsers.require(request), body);
  }

  @PostMapping("/api/lms/assignments/{id}/members")
  public LearningAssignmentView assignMembers(
      @PathVariable UUID id, @RequestBody AssignmentMembersRequest body, HttpServletRequest request) {
    return lms.assignMembers(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/api/lms/assignments/{id}/publish")
  public LearningAssignmentView publishAssignment(@PathVariable UUID id, HttpServletRequest request) {
    return lms.publishAssignment(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/lms/my-learning")
  public List<StudentAssignmentView> myLearning(HttpServletRequest request) {
    return lms.myLearning(CurrentUsers.require(request));
  }

  @PostMapping("/api/lms/progress")
  public void upsertProgress(@Valid @RequestBody ProgressUpsertRequest body, HttpServletRequest request) {
    lms.upsertProgress(CurrentUsers.require(request), body);
  }
}