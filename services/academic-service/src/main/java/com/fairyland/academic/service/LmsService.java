package com.fairyland.academic.service;

import com.fairyland.academic.domain.ContentLibraryItem;
import com.fairyland.academic.domain.LearningAssignment;
import com.fairyland.academic.domain.LearningAssignmentStudent;
import com.fairyland.academic.domain.LearningAssignmentTeacher;
import com.fairyland.academic.domain.LearningPlan;
import com.fairyland.academic.domain.LearningPlanItem;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.StudentContentProgress;
import com.fairyland.academic.dto.LmsDtos.AssignmentMembersRequest;
import com.fairyland.academic.dto.LmsDtos.ContentLibraryItemView;
import com.fairyland.academic.dto.LmsDtos.LearningAssignmentView;
import com.fairyland.academic.dto.LmsDtos.LearningPlanDetailView;
import com.fairyland.academic.dto.LmsDtos.LearningPlanView;
import com.fairyland.academic.dto.LmsDtos.PlanItemInput;
import com.fairyland.academic.dto.LmsDtos.PlanItemView;
import com.fairyland.academic.dto.LmsDtos.ProgressUpsertRequest;
import com.fairyland.academic.dto.LmsDtos.ReplacePlanItemsRequest;
import com.fairyland.academic.dto.LmsDtos.StudentAssignmentView;
import com.fairyland.academic.dto.LmsDtos.StudentPlanItemView;
import com.fairyland.academic.dto.LmsDtos.UpsertAssignmentRequest;
import com.fairyland.academic.dto.LmsDtos.UpsertLearningPlanRequest;
import com.fairyland.academic.repo.LearningAssignmentRepository;
import com.fairyland.academic.repo.LearningAssignmentStudentRepository;
import com.fairyland.academic.repo.LearningAssignmentTeacherRepository;
import com.fairyland.academic.repo.LearningPlanItemRepository;
import com.fairyland.academic.repo.LearningPlanRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.StudentContentProgressRepository;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class LmsService {
  private final LearningPlanRepository plans;
  private final LearningPlanItemRepository planItems;
  private final LearningAssignmentRepository assignments;
  private final LearningAssignmentTeacherRepository assignmentTeachers;
  private final LearningAssignmentStudentRepository assignmentStudents;
  private final SectionEnrollmentRepository sectionEnrollments;
  private final StudentContentProgressRepository progress;
  private final ContentLibraryService library;

  public LmsService(
      LearningPlanRepository plans,
      LearningPlanItemRepository planItems,
      LearningAssignmentRepository assignments,
      LearningAssignmentTeacherRepository assignmentTeachers,
      LearningAssignmentStudentRepository assignmentStudents,
      SectionEnrollmentRepository sectionEnrollments,
      StudentContentProgressRepository progress,
      ContentLibraryService library) {
    this.plans = plans;
    this.planItems = planItems;
    this.assignments = assignments;
    this.assignmentTeachers = assignmentTeachers;
    this.assignmentStudents = assignmentStudents;
    this.sectionEnrollments = sectionEnrollments;
    this.progress = progress;
    this.library = library;
  }

  @Transactional(readOnly = true)
  public List<LearningPlanView> listPlans() {
    List<LearningPlanView> out = new ArrayList<>();
    for (LearningPlan plan : plans.findAllByOrderByUpdatedAtDesc()) {
      out.add(planSummary(plan));
    }
    return out;
  }

  @Transactional
  public LearningPlanDetailView createPlan(AuthenticatedUser user, UpsertLearningPlanRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningPlan plan = new LearningPlan();
    plan.setTitle(trim(body.title(), 255));
    plan.setDescription(trim(body.description(), 4000));
    plan.setCatalogSubjectId(body.catalogSubjectId());
    plan.setCatalogCourseId(body.catalogCourseId());
    plan.setCreatedBy(user.id());
    plans.save(plan);
    return planDetail(plan.getId());
  }

  @Transactional(readOnly = true)
  public LearningPlanDetailView planDetail(UUID id) {
    LearningPlan plan = requirePlan(id);
    return new LearningPlanDetailView(
        plan.getId(),
        plan.getTitle(),
        plan.getDescription(),
        plan.getCatalogSubjectId(),
        plan.getCatalogCourseId(),
        plan.getStatus(),
        mapPlanItems(plan.getId()),
        plan.getCreatedAt(),
        plan.getUpdatedAt());
  }

  @Transactional
  public LearningPlanDetailView replaceItems(AuthenticatedUser user, UUID planId, ReplacePlanItemsRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningPlan plan = requirePlan(planId);
    planItems.deleteByPlanId(plan.getId());
    for (PlanItemInput input : body.items()) {
      LearningPlanItem row = new LearningPlanItem();
      row.setPlanId(plan.getId());
      row.setSequenceNo(input.sequenceNo());
      row.setContentLibraryId(input.contentLibraryId());
      row.setCourseLessonId(input.courseLessonId());
      row.setItemType(input.itemType().trim().toUpperCase());
      row.setTitle(trim(input.title(), 255));
      row.setMandatory(input.mandatory() == null || input.mandatory());
      planItems.save(row);
    }
    plan.setUpdatedAt(Instant.now());
    plans.save(plan);
    return planDetail(plan.getId());
  }

  @Transactional
  public LearningPlanDetailView publishPlan(AuthenticatedUser user, UUID planId) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningPlan plan = requirePlan(planId);
    if (planItems.findByPlanIdOrderBySequenceNoAsc(plan.getId()).isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Add at least one item before publishing the plan");
    }
    plan.setStatus("PUBLISHED");
    plans.save(plan);
    return planDetail(plan.getId());
  }

  @Transactional(readOnly = true)
  public List<LearningAssignmentView> listAssignments() {
    List<LearningAssignmentView> out = new ArrayList<>();
    for (LearningAssignment row : assignments.findAllByOrderByUpdatedAtDesc()) {
      out.add(assignmentView(row));
    }
    return out;
  }

  @Transactional
  public LearningAssignmentView createAssignment(AuthenticatedUser user, UpsertAssignmentRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningPlan plan = requirePlan(body.planId());
    LearningAssignment row = new LearningAssignment();
    row.setPlanId(plan.getId());
    row.setTitle(trim(body.title(), 255));
    row.setSectionId(body.sectionId());
    row.setCourseId(body.courseId());
    row.setStartAt(body.startAt());
    row.setEndAt(body.endAt());
    row.setCreatedBy(user.id());
    assignments.save(row);
    return assignmentView(row);
  }

  @Transactional
  public LearningAssignmentView assignMembers(AuthenticatedUser user, UUID assignmentId, AssignmentMembersRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningAssignment row = requireAssignment(assignmentId);
    if (body.teacherIds() != null) {
      assignmentTeachers.deleteByAssignmentId(row.getId());
      for (UUID teacherId : body.teacherIds()) {
        LearningAssignmentTeacher link = new LearningAssignmentTeacher();
        link.setAssignmentId(row.getId());
        link.setTeacherId(teacherId);
        assignmentTeachers.save(link);
      }
    }
    if (body.studentUserIds() != null) {
      assignmentStudents.deleteByAssignmentId(row.getId());
      for (UUID studentId : body.studentUserIds()) {
        LearningAssignmentStudent link = new LearningAssignmentStudent();
        link.setAssignmentId(row.getId());
        link.setStudentUserId(studentId);
        assignmentStudents.save(link);
      }
    }
    row.setUpdatedAt(Instant.now());
    assignments.save(row);
    return assignmentView(row);
  }

  @Transactional
  public LearningAssignmentView publishAssignment(AuthenticatedUser user, UUID assignmentId) {
    AccessGuard.requireTeacherOrAdmin(user);
    LearningAssignment row = requireAssignment(assignmentId);
    LearningPlan plan = requirePlan(row.getPlanId());
    if (!"PUBLISHED".equals(plan.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Publish the learning plan first");
    }
    if (row.getSectionId() != null) {
      Set<UUID> existing = new HashSet<>();
      for (LearningAssignmentStudent link : assignmentStudents.findByAssignmentId(row.getId())) {
        existing.add(link.getStudentUserId());
      }
      for (SectionEnrollment enrollment : sectionEnrollments.findBySectionIdAndStatus(row.getSectionId(), "ACTIVE")) {
        if (existing.add(enrollment.getStudentUserId())) {
          LearningAssignmentStudent link = new LearningAssignmentStudent();
          link.setAssignmentId(row.getId());
          link.setStudentUserId(enrollment.getStudentUserId());
          assignmentStudents.save(link);
        }
      }
    }
    row.setStatus("PUBLISHED");
    row.setPublishedAt(Instant.now());
    assignments.save(row);
    return assignmentView(row);
  }

  @Transactional(readOnly = true)
  public List<StudentAssignmentView> myLearning(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    Set<UUID> ids = new HashSet<>();
    for (LearningAssignmentStudent link : assignmentStudents.findByStudentUserId(user.id())) {
      ids.add(link.getAssignmentId());
    }
    for (SectionEnrollment enrollment : sectionEnrollments.findByStudentUserIdAndStatus(user.id(), "ACTIVE")) {
      for (LearningAssignment assignment : assignments.findBySectionIdAndStatus(enrollment.getSectionId(), "PUBLISHED")) {
        ids.add(assignment.getId());
      }
    }
    List<StudentAssignmentView> out = new ArrayList<>();
    for (UUID assignmentId : ids) {
      LearningAssignment assignment = assignments.findById(assignmentId).orElse(null);
      if (assignment == null || !"PUBLISHED".equals(assignment.getStatus())) {
        continue;
      }
      LearningPlan plan = requirePlan(assignment.getPlanId());
      List<PlanItemView> items = mapPlanItems(plan.getId());
      List<UUID> libraryIds = new ArrayList<>();
      for (PlanItemView item : items) {
        if (item.contentLibraryId() != null) {
          libraryIds.add(item.contentLibraryId());
        }
      }
      Map<UUID, StudentContentProgress> progressByLibrary = new LinkedHashMap<>();
      if (!libraryIds.isEmpty()) {
        for (StudentContentProgress row : progress.findByStudentIdAndContentLibraryIdIn(user.id(), libraryIds)) {
          progressByLibrary.put(row.getContentLibraryId(), row);
        }
      }
      List<StudentPlanItemView> studentItems = new ArrayList<>();
      for (PlanItemView item : items) {
        ContentLibraryItemView content = null;
        StudentContentProgress prog = null;
        if (item.contentLibraryId() != null) {
          ContentLibraryItem lib = library.require(item.contentLibraryId());
          content = library.toView(lib);
          prog = progressByLibrary.get(item.contentLibraryId());
        }
        studentItems.add(
            new StudentPlanItemView(
                item,
                content,
                prog == null ? 0 : prog.getCompletionPercent(),
                prog != null && prog.isCompleted(),
                prog == null ? 0 : prog.getPositionSeconds()));
      }
      out.add(
          new StudentAssignmentView(
              assignment.getId(),
              assignment.getTitle(),
              plan.getTitle(),
              assignment.getStartAt(),
              assignment.getEndAt(),
              studentItems));
    }
    out.sort((a, b) -> a.title().compareToIgnoreCase(b.title()));
    return out;
  }

  @Transactional
  public void upsertProgress(AuthenticatedUser user, ProgressUpsertRequest body) {
    AccessGuard.requireCoachingAccess(user);
    library.require(body.contentLibraryId());
    StudentContentProgress row =
        progress
            .findByContentLibraryIdAndStudentId(body.contentLibraryId(), user.id())
            .orElseGet(StudentContentProgress::new);
    row.setContentLibraryId(body.contentLibraryId());
    row.setStudentId(user.id());
    row.setPositionSeconds(Math.max(0, body.positionSeconds()));
    row.setWatchedSeconds(Math.max(0, body.watchedSeconds()));
    row.setCompletionPercent(Math.min(100, Math.max(0, body.completionPercent())));
    row.setCompleted(body.completed());
    progress.save(row);
  }

  private LearningPlanView planSummary(LearningPlan plan) {
    int count = planItems.findByPlanIdOrderBySequenceNoAsc(plan.getId()).size();
    return new LearningPlanView(
        plan.getId(),
        plan.getTitle(),
        plan.getDescription(),
        plan.getCatalogSubjectId(),
        plan.getCatalogCourseId(),
        plan.getStatus(),
        count,
        plan.getCreatedAt(),
        plan.getUpdatedAt());
  }

  private List<PlanItemView> mapPlanItems(UUID planId) {
    List<PlanItemView> out = new ArrayList<>();
    for (LearningPlanItem row : planItems.findByPlanIdOrderBySequenceNoAsc(planId)) {
      out.add(
          new PlanItemView(
              row.getId(),
              row.getSequenceNo(),
              row.getContentLibraryId(),
              row.getCourseLessonId(),
              row.getItemType(),
              row.getTitle(),
              row.isMandatory(),
              row.getAvailableFrom(),
              row.getAvailableUntil()));
    }
    return out;
  }

  private LearningAssignmentView assignmentView(LearningAssignment row) {
    LearningPlan plan = requirePlan(row.getPlanId());
    List<UUID> teachers = new ArrayList<>();
    for (LearningAssignmentTeacher link : assignmentTeachers.findByAssignmentId(row.getId())) {
      teachers.add(link.getTeacherId());
    }
    List<UUID> students = new ArrayList<>();
    for (LearningAssignmentStudent link : assignmentStudents.findByAssignmentId(row.getId())) {
      students.add(link.getStudentUserId());
    }
    return new LearningAssignmentView(
        row.getId(),
        row.getPlanId(),
        plan.getTitle(),
        row.getTitle(),
        row.getSectionId(),
        row.getCourseId(),
        row.getStatus(),
        row.getStartAt(),
        row.getEndAt(),
        row.getPublishedAt(),
        teachers,
        students,
        row.getCreatedAt(),
        row.getUpdatedAt());
  }

  private LearningPlan requirePlan(UUID id) {
    return plans.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Learning plan not found"));
  }

  private LearningAssignment requireAssignment(UUID id) {
    return assignments
        .findById(id)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Learning assignment not found"));
  }

  private static String trim(String raw, int max) {
    if (raw == null || raw.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Title is required");
    }
    String value = raw.trim();
    return value.length() > max ? value.substring(0, max) : value;
  }
}