package com.fairyland.academic.web;

import com.fairyland.academic.dto.ClassCatalogDtos.AssignBatchMembersRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignBatchMembersResponse;
import com.fairyland.academic.dto.ClassCatalogDtos.BatchAssignmentView;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignSubjectTeacherRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.CopyClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.DashboardView;
import com.fairyland.academic.dto.ClassCatalogDtos.EnrollStudentRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.EnrollmentView;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassAttendanceMark;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassRescheduleRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.ExtraClassView;
import com.fairyland.academic.dto.ClassCatalogDtos.GradeClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.GradeClassView;
import com.fairyland.academic.dto.ClassCatalogDtos.MyBatchView;
import com.fairyland.academic.dto.ClassCatalogDtos.PagedClassEnrollments;
import com.fairyland.academic.dto.ClassCatalogDtos.PagedTeacherRoster;
import com.fairyland.academic.dto.ClassCatalogDtos.ScheduleConflictCheck;
import com.fairyland.academic.dto.ClassCatalogDtos.ScheduleConflictResult;
import com.fairyland.academic.service.ClassTeacherRosterService;
import com.fairyland.academic.dto.ClassCatalogDtos.SectionRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SectionView;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignStudentSubjectsRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectChapterView;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectChapterTitleRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectTitlePatchRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectView;
import com.fairyland.academic.dto.ClassCatalogDtos.TeacherOption;
import com.fairyland.academic.dto.ClassCatalogDtos.PromoteStudentRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.TransferStudentRequest;
import com.fairyland.academic.service.ClassCatalogService;
import com.fairyland.academic.service.ExtraClassService;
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
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/class-catalog")
public class ClassCatalogController {
  private final ClassCatalogService catalog;
  private final ClassTeacherRosterService teacherRoster;
  private final ExtraClassService extraClasses;

  @Autowired
  public ClassCatalogController(
      ClassCatalogService catalog, ClassTeacherRosterService teacherRoster, ExtraClassService extraClasses) {
    this.catalog = catalog;
    this.teacherRoster = teacherRoster;
    this.extraClasses = extraClasses;
  }

  @GetMapping("/dashboard")
  public DashboardView dashboard(HttpServletRequest request) {
    return catalog.dashboard(CurrentUsers.require(request));
  }

  @GetMapping("/batches/mine")
  public List<MyBatchView> myBatches(HttpServletRequest request) {
    return catalog.myBatches(CurrentUsers.require(request));
  }

  @GetMapping("/teachers")
  public List<TeacherOption> teachers(HttpServletRequest request) {
    return catalog.teachers(CurrentUsers.require(request));
  }

  @GetMapping("/teacher-roster")
  public PagedTeacherRoster teacherRoster(
      @RequestParam(required = false) String q,
      @RequestParam(required = false) UUID classId,
      @RequestParam(required = false) UUID sectionId,
      @RequestParam(required = false) String subject,
      @RequestParam(required = false) String timeSlot,
      @RequestParam(required = false) String availability,
      @RequestParam(required = false) String assignmentStatus,
      @RequestParam(required = false) String tile,
      @RequestParam(defaultValue = "name") String sort,
      @RequestParam(defaultValue = "asc") String sortDir,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "25") int size,
      HttpServletRequest request) {
    return teacherRoster.roster(
        CurrentUsers.require(request),
        q,
        classId,
        sectionId,
        subject,
        timeSlot,
        availability,
        assignmentStatus,
        tile,
        sort,
        sortDir,
        page,
        size);
  }

  @PostMapping("/teacher-roster/check-schedule")
  public ScheduleConflictResult checkSchedule(
      @Valid @RequestBody ScheduleConflictCheck body, HttpServletRequest request) {
    return teacherRoster.checkSchedule(CurrentUsers.require(request), body);
  }

  @GetMapping("/classes")
  public List<GradeClassView> classes(
      @RequestParam(required = false) String academicYear,
      @RequestParam(required = false) String search,
      @RequestParam(required = false) String status,
      @RequestParam(defaultValue = "false") boolean includeArchived,
      HttpServletRequest request) {
    return catalog.listClasses(CurrentUsers.require(request), academicYear, search, status, includeArchived);
  }

  @PostMapping("/classes")
  @ResponseStatus(HttpStatus.CREATED)
  public GradeClassView createClass(@Valid @RequestBody GradeClassRequest body, HttpServletRequest request) {
    return catalog.createClass(CurrentUsers.require(request), body);
  }

  @GetMapping("/classes/{id}")
  public GradeClassView getClass(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.getClass(CurrentUsers.require(request), id);
  }

  @PutMapping("/classes/{id}")
  public GradeClassView updateClass(
      @PathVariable UUID id, @Valid @RequestBody GradeClassRequest body, HttpServletRequest request) {
    return catalog.updateClass(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/classes/{id}/copy")
  @ResponseStatus(HttpStatus.CREATED)
  public GradeClassView copyClass(
      @PathVariable UUID id, @Valid @RequestBody CopyClassRequest body, HttpServletRequest request) {
    return catalog.copyClass(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/classes/{id}/students")
  public PagedClassEnrollments classStudents(
      @PathVariable UUID id,
      @RequestParam(required = false) UUID sectionId,
      @RequestParam(required = false) String status,
      @RequestParam(required = false) String q,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "25") int size,
      HttpServletRequest request) {
    return catalog.searchClassStudents(CurrentUsers.require(request), id, sectionId, status, q, page, size);
  }

  @GetMapping("/classes/{id}/sections")
  public List<SectionView> sections(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.listSections(CurrentUsers.require(request), id);
  }

  @PostMapping("/classes/{id}/sections")
  @ResponseStatus(HttpStatus.CREATED)
  public SectionView createSection(
      @PathVariable UUID id, @Valid @RequestBody SectionRequest body, HttpServletRequest request) {
    return catalog.createSection(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/sections/{id}")
  public SectionView updateSection(
      @PathVariable UUID id, @Valid @RequestBody SectionRequest body, HttpServletRequest request) {
    return catalog.updateSection(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/classes/{id}/subjects")
  public List<SubjectView> subjects(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.listSubjects(CurrentUsers.require(request), id);
  }

  @PostMapping("/classes/{id}/subjects")
  @ResponseStatus(HttpStatus.CREATED)
  public SubjectView createSubject(
      @PathVariable UUID id, @Valid @RequestBody SubjectRequest body, HttpServletRequest request) {
    return catalog.createSubject(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/subjects")
  public List<SubjectView> allSubjects(HttpServletRequest request) {
    return catalog.listAllSubjects(CurrentUsers.require(request));
  }

  @PutMapping("/subjects/{id}")
  public SubjectView updateSubject(
      @PathVariable UUID id, @Valid @RequestBody SubjectRequest body, HttpServletRequest request) {
    return catalog.updateSubject(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/subjects/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteSubject(@PathVariable UUID id, HttpServletRequest request) {
    catalog.deleteSubject(CurrentUsers.require(request), id);
  }

  @GetMapping("/subjects/{id}/chapters")
  public List<SubjectChapterView> subjectChapters(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.listSubjectChapters(CurrentUsers.require(request), id);
  }

  @PostMapping("/subjects/{id}/chapters")
  @ResponseStatus(HttpStatus.CREATED)
  public SubjectChapterView addSubjectChapter(
      @PathVariable UUID id, @Valid @RequestBody SubjectChapterTitleRequest body, HttpServletRequest request) {
    return catalog.addSubjectChapter(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/subject-chapters/{id}")
  public SubjectChapterView updateSubjectChapter(
      @PathVariable UUID id, @Valid @RequestBody SubjectChapterTitleRequest body, HttpServletRequest request) {
    return catalog.updateSubjectChapter(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/subject-chapters/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteSubjectChapter(@PathVariable UUID id, HttpServletRequest request) {
    catalog.deleteSubjectChapter(CurrentUsers.require(request), id);
  }

  @PatchMapping("/subjects/{id}/title")
  public SubjectView renameSubject(
      @PathVariable UUID id, @Valid @RequestBody SubjectTitlePatchRequest body, HttpServletRequest request) {
    return catalog.renameSubject(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/extra-classes")
  public List<ExtraClassView> extraClasses(
      @RequestParam(required = false) UUID classId, HttpServletRequest request) {
    return extraClasses.list(CurrentUsers.require(request), classId);
  }

  @PostMapping("/extra-classes")
  @ResponseStatus(HttpStatus.CREATED)
  public ExtraClassView scheduleExtraClass(
      @Valid @RequestBody ExtraClassRequest body, HttpServletRequest request) {
    return extraClasses.schedule(CurrentUsers.require(request), body);
  }

  @PostMapping("/extra-classes/{id}/status")
  public ExtraClassView extraClassStatus(
      @PathVariable UUID id, @RequestParam String value, HttpServletRequest request) {
    return extraClasses.updateStatus(CurrentUsers.require(request), id, value);
  }

  @PostMapping("/extra-classes/{id}/reschedule")
  public ExtraClassView rescheduleExtraClass(
      @PathVariable UUID id, @Valid @RequestBody ExtraClassRescheduleRequest body, HttpServletRequest request) {
    return extraClasses.reschedule(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/extra-classes/{id}/attendance")
  public ExtraClassView extraClassAttendance(
      @PathVariable UUID id, @RequestBody List<ExtraClassAttendanceMark> marks, HttpServletRequest request) {
    return extraClasses.markAttendance(CurrentUsers.require(request), id, marks);
  }

  @PostMapping("/sections/{id}/subject-teachers")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void assignSubjectTeacher(
      @PathVariable UUID id, @Valid @RequestBody AssignSubjectTeacherRequest body, HttpServletRequest request) {
    catalog.assignSubjectTeacher(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/sections/{id}/enrollments")
  public List<EnrollmentView> enrollments(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.listEnrollments(CurrentUsers.require(request), id);
  }

  @GetMapping("/sections/{id}/assignments")
  public BatchAssignmentView batchAssignments(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.batchAssignment(CurrentUsers.require(request), id);
  }

  @PostMapping("/sections/{id}/assign-members")
  public AssignBatchMembersResponse assignMembers(
      @PathVariable UUID id, @Valid @RequestBody AssignBatchMembersRequest body, HttpServletRequest request) {
    return catalog.assignBatchMembers(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/sections/{id}/enrollments")
  @ResponseStatus(HttpStatus.CREATED)
  public EnrollmentView enroll(
      @PathVariable UUID id, @Valid @RequestBody EnrollStudentRequest body, HttpServletRequest request) {
    return catalog.enrollStudent(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/students/{studentUserId}/subjects")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void assignStudentSubjects(
      @PathVariable UUID studentUserId,
      @Valid @RequestBody AssignStudentSubjectsRequest body,
      HttpServletRequest request) {
    catalog.assignStudentSubjects(CurrentUsers.require(request), studentUserId, body);
  }

  @PostMapping("/enrollments/{id}/transfer")
  public EnrollmentView transfer(
      @PathVariable UUID id, @Valid @RequestBody TransferStudentRequest body, HttpServletRequest request) {
    return catalog.transferStudent(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/enrollments/{id}/promote")
  public EnrollmentView promote(
      @PathVariable UUID id, @Valid @RequestBody PromoteStudentRequest body, HttpServletRequest request) {
    return catalog.promoteStudent(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/classes/{id}/promote")
  public List<EnrollmentView> promoteClass(
      @PathVariable UUID id, @Valid @RequestBody PromoteStudentRequest body, HttpServletRequest request) {
    return catalog.promoteClass(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/enrollments/{id}/withdraw")
  public EnrollmentView withdraw(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.withdrawStudent(CurrentUsers.require(request), id);
  }
}
