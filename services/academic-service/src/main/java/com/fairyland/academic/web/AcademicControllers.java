package com.fairyland.academic.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.BatchInfo;
import com.fairyland.common.dto.InternalDtos.CourseInfo;
import com.fairyland.common.dto.InternalDtos.IdList;
import com.fairyland.common.dto.InternalDtos.LiveClassScheduleInfo;
import com.fairyland.common.dto.InternalDtos.RecipientList;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.Material;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.AnnouncementResponse;
import com.fairyland.academic.dto.AcademicDtos.AssignTeacherRequest;
import com.fairyland.academic.dto.AcademicDtos.CourseDetail;
import com.fairyland.academic.dto.AcademicDtos.CoursePricingView;
import com.fairyland.academic.dto.AcademicDtos.CourseSummary;
import com.fairyland.academic.dto.AcademicDtos.EnrollmentView;
import com.fairyland.common.dto.InternalDtos.CourseQuote;
import com.fairyland.academic.dto.AcademicDtos.CreateAnnouncementRequest;
import com.fairyland.academic.dto.AcademicDtos.CreateFolderRequest;
import com.fairyland.academic.dto.AcademicDtos.FolderResponse;
import com.fairyland.academic.dto.AcademicDtos.LibraryResponse;
import com.fairyland.academic.dto.AcademicDtos.MaterialResponse;
import com.fairyland.academic.dto.AcademicDtos.PlayUrlResponse;
import com.fairyland.academic.dto.AcademicDtos.StorageStatusResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoGroupResponse;
import com.fairyland.academic.dto.AcademicDtos.SubjectResponse;
import com.fairyland.academic.dto.AcademicDtos.TeacherAssignmentResponse;
import com.fairyland.academic.dto.AcademicDtos.UpsertCourseRequest;
import com.fairyland.academic.dto.AcademicDtos.UpsertSubjectRequest;
import com.fairyland.academic.service.AccessService;
import com.fairyland.academic.service.AnnouncementService;
import com.fairyland.academic.service.ClassCatalogService;
import com.fairyland.academic.service.CourseService;
import com.fairyland.academic.service.LiveClassSchedulingService;
import com.fairyland.common.dto.InternalDtos.GradeSubjectInfo;
import com.fairyland.academic.service.FolderService;
import com.fairyland.academic.service.MaterialService;
import com.fairyland.web.CurrentUsers;
import com.fairyland.web.FileResponses;
import com.fairyland.web.MediaTypes;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;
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
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;
import org.springframework.http.ResponseEntity;

@RestController
class CourseController {
  private final CourseService courses;

  @Autowired
  CourseController(CourseService courses) {
    this.courses = courses;
  }

  @GetMapping("/api/courses")
  List<CourseSummary> list(HttpServletRequest request) {
    return courses.list(CurrentUsers.require(request));
  }

  @GetMapping("/api/me/courses")
  List<CourseSummary> mine(HttpServletRequest request) {
    return courses.mine(CurrentUsers.require(request));
  }

  @GetMapping("/api/me/course-library")
  com.fairyland.academic.dto.AcademicDtos.CourseLibraryResponse library(HttpServletRequest request) {
    return courses.library(CurrentUsers.require(request));
  }

  @PostMapping("/api/courses")
  CourseDetail create(@Valid @RequestBody UpsertCourseRequest body, HttpServletRequest request) {
    return courses.create(CurrentUsers.require(request), body);
  }

  @GetMapping("/api/courses/{id}")
  CourseDetail get(@PathVariable UUID id, HttpServletRequest request) {
    return courses.get(CurrentUsers.require(request), id);
  }

  @GetMapping({"/api/courses/{id}/pricing", "/api/coaching/courses/{id}/pricing"})
  CoursePricingView pricing(@PathVariable UUID id, HttpServletRequest request) {
    return courses.pricing(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/coaching/courses")
  List<CourseSummary> coachingList(HttpServletRequest request) {
    return courses.list(CurrentUsers.require(request));
  }

  @GetMapping("/api/coaching/courses/{id}")
  CourseDetail coachingGet(@PathVariable UUID id, HttpServletRequest request) {
    return courses.get(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/coaching/enrollments/checkout")
  EnrollmentView checkoutFree(@RequestBody CheckoutRequest body, HttpServletRequest request) {
    return courses.enrollFree(CurrentUsers.require(request), body.courseId());
  }

  @GetMapping("/api/coaching/enrollments/my-courses")
  List<EnrollmentView> myEnrollments(HttpServletRequest request) {
    return courses.myEnrollments(CurrentUsers.require(request));
  }

  @GetMapping("/api/coaching/enrollments/{enrollmentId}")
  EnrollmentView enrollment(@PathVariable UUID enrollmentId, HttpServletRequest request) {
    return courses.enrollment(CurrentUsers.require(request), enrollmentId);
  }

  @PostMapping("/api/admin/coaching/enrollments/{enrollmentId}/status")
  EnrollmentView adminStatus(
      @PathVariable UUID enrollmentId,
      @RequestBody EnrollmentStatusRequest body,
      HttpServletRequest request) {
    return courses.setEnrollmentStatus(CurrentUsers.require(request), enrollmentId, body.status(), body.remarks());
  }

  @PostMapping("/api/admin/coaching/enrollments/{enrollmentId}/extend")
  EnrollmentView extend(
      @PathVariable UUID enrollmentId,
      @RequestBody ExtendEnrollmentRequest body,
      HttpServletRequest request) {
    return courses.extend(CurrentUsers.require(request), enrollmentId, body.extraDays(), body.remarks());
  }

  record CheckoutRequest(@NotNull UUID courseId) {}

  record EnrollmentStatusRequest(@NotBlank String status, String remarks) {}

  record ExtendEnrollmentRequest(int extraDays, String remarks) {}

  @PutMapping("/api/courses/{id}")
  CourseDetail update(@PathVariable UUID id, @Valid @RequestBody UpsertCourseRequest body, HttpServletRequest request) {
    return courses.update(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/api/courses/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void delete(@PathVariable UUID id, HttpServletRequest request) {
    courses.delete(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/courses/{id}/subjects")
  SubjectResponse addSubject(@PathVariable UUID id, @Valid @RequestBody UpsertSubjectRequest body, HttpServletRequest request) {
    return courses.addSubject(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/api/courses/{id}/teachers")
  TeacherAssignmentResponse assign(@PathVariable UUID id, @Valid @RequestBody AssignTeacherRequest body, HttpServletRequest request) {
    return courses.assign(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/api/courses/{courseId}/teachers/{teacherId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void unassign(
      @PathVariable UUID courseId,
      @PathVariable UUID teacherId,
      @RequestParam(required = false) UUID subjectId,
      HttpServletRequest request) {
    courses.unassign(CurrentUsers.require(request), courseId, teacherId, subjectId);
  }
}

@RestController
class SubjectController {
  private final CourseService courses;
  private final MaterialService materials;
  private final FolderService folders;

  @Autowired
  SubjectController(CourseService courses, MaterialService materials, FolderService folders) {
    this.courses = courses;
    this.materials = materials;
    this.folders = folders;
  }

  @GetMapping("/api/subjects/{id}")
  SubjectResponse get(@PathVariable UUID id, HttpServletRequest request) {
    SubjectResponse subject = courses.subject(CurrentUsers.require(request), id);
    return new SubjectResponse(
        subject.id(),
        subject.courseId(),
        subject.title(),
        subject.description(),
        subject.sortOrder(),
        subject.locked(),
        subject.locked() ? List.of() : materials.list(CurrentUsers.require(request), id));
  }

  @PutMapping("/api/subjects/{id}")
  SubjectResponse update(@PathVariable UUID id, @Valid @RequestBody UpsertSubjectRequest body, HttpServletRequest request) {
    return courses.updateSubject(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/api/subjects/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void delete(@PathVariable UUID id, HttpServletRequest request) {
    courses.deleteSubject(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/subjects/{id}/materials")
  List<MaterialResponse> materials(@PathVariable UUID id, HttpServletRequest request) {
    return materials.list(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/subjects/{id}/library")
  LibraryResponse library(@PathVariable UUID id, @RequestParam(required = false) UUID folderId, HttpServletRequest request) {
    return folders.library(CurrentUsers.require(request), id, folderId);
  }

  @PostMapping("/api/subjects/{id}/folders")
  FolderResponse createFolder(@PathVariable UUID id, @Valid @RequestBody CreateFolderRequest body, HttpServletRequest request) {
    return folders.create(CurrentUsers.require(request), id, body.name(), body.parentId());
  }

  @DeleteMapping("/api/subjects/{subjectId}/folders/{folderId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void deleteFolder(@PathVariable UUID subjectId, @PathVariable UUID folderId, HttpServletRequest request) {
    folders.requireInSubject(folderId, subjectId);
    folders.delete(CurrentUsers.require(request), folderId);
  }

  @PostMapping("/api/subjects/{id}/materials")
  MaterialResponse upload(
      @PathVariable UUID id,
      @RequestParam(required = false) UUID folderId,
      @RequestParam(required = false) String title,
      @RequestParam(required = false) String description,
      @RequestParam("file") MultipartFile file,
      @RequestParam(value = "image", required = false) MultipartFile image,
      HttpServletRequest request) {
    return materials.upload(CurrentUsers.require(request), id, folderId, title, description, file, image);
  }
}

@RestController
class MaterialController {
  private final MaterialService materials;

  @Autowired
  MaterialController(MaterialService materials) {
    this.materials = materials;
  }

  @GetMapping("/api/materials/videos")
  List<VideoGroupResponse> videos(HttpServletRequest request) {
    return materials.links(CurrentUsers.require(request));
  }

  @GetMapping("/api/materials/storage-status")
  StorageStatusResponse storageStatus(HttpServletRequest request) {
    CurrentUsers.require(request);
    return materials.storageStatus();
  }

  @GetMapping("/api/materials/{id}/file")
  ResponseEntity<StreamingResponseBody> file(@PathVariable UUID id, HttpServletRequest request) {
    Material material = materials.open(CurrentUsers.require(request), id);
    if (MaterialService.isVideoMaterial(material)) {
      String type = MediaTypes.videoContentType(material.getFileName(), material.getContentType());
      return FileResponses.streamMedia(
          request,
          type,
          material.getSizeBytes(),
          () -> materials.stream(material),
          (start, end) -> materials.streamRange(material, start, end));
    }
    return FileResponses.attachment(material.getFileName(), material.getContentType(), material.getSizeBytes(), materials.stream(material));
  }

  @GetMapping("/api/materials/{id}/play-url")
  PlayUrlResponse playUrl(@PathVariable UUID id, HttpServletRequest request) {
    return materials.playUrl(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/materials/{id}/image")
  ResponseEntity<StreamingResponseBody> image(@PathVariable UUID id, HttpServletRequest request) {
    Material material = materials.open(CurrentUsers.require(request), id);
    return FileResponses.inline(material.getCoverContentType(), materials.cover(material));
  }
}

@RestController
class AnnouncementController {
  private final AnnouncementService announcements;

  @Autowired
  AnnouncementController(AnnouncementService announcements) {
    this.announcements = announcements;
  }

  @GetMapping("/api/announcements")
  List<AnnouncementResponse> list(HttpServletRequest request) {
    return announcements.list(CurrentUsers.require(request));
  }

  @PostMapping("/api/announcements")
  AnnouncementResponse create(@Valid @RequestBody CreateAnnouncementRequest body, HttpServletRequest request) {
    return announcements.create(CurrentUsers.require(request), body);
  }

  @DeleteMapping("/api/announcements/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void delete(@PathVariable UUID id, HttpServletRequest request) {
    announcements.delete(CurrentUsers.require(request), id);
  }
}

@RestController
class InternalAcademicController {
  private final AccessService access;
  private final CourseService courses;
  private final ClassCatalogService classCatalog;
  private final LiveClassSchedulingService liveClassScheduling;

  @Autowired
  InternalAcademicController(
      AccessService access,
      CourseService courses,
      ClassCatalogService classCatalog,
      LiveClassSchedulingService liveClassScheduling) {
    this.access = access;
    this.courses = courses;
    this.classCatalog = classCatalog;
    this.liveClassScheduling = liveClassScheduling;
  }

  @GetMapping("/internal/courses/{id}")
  CourseInfo course(@PathVariable UUID id) {
    Course course = access.requireCourse(id);
    return new CourseInfo(
        course.getId(),
        course.getTitle(),
        course.getPriceInr(),
        course.getStartAt(),
        course.getEndAt(),
        course.isPublished(),
        course.isFree());
  }

  @GetMapping("/internal/courses/{id}/quote")
  CourseQuote quote(@PathVariable UUID id, @RequestParam(required = false) UUID planId) {
    return courses.quote(id, planId);
  }

  @GetMapping("/internal/subjects/{id}")
  SubjectInfo subject(@PathVariable UUID id) {
    Subject subject = courses.requireSubject(id);
    Course course = access.requireCourse(subject.getCourseId());
    return new SubjectInfo(subject.getId(), course.getId(), subject.getTitle(), course.getTitle(), course.getStartAt(), course.getEndAt());
  }

  @GetMapping("/internal/scheduling-subjects/{id}")
  SubjectInfo schedulingSubject(@PathVariable UUID id, @RequestParam UUID createdBy) {
    return courses.resolveSubjectForLiveScheduling(id, createdBy);
  }

  @GetMapping("/internal/grade-subjects/{id}")
  GradeSubjectInfo gradeSubject(@PathVariable UUID id) {
    return classCatalog.gradeSubjectInfo(id);
  }

  @GetMapping("/internal/access")
  AccessInfo access(@RequestParam UUID courseId, @RequestParam UUID userId, @RequestParam Role role) {
    return access.describe(courseId, userId, role);
  }

  @GetMapping("/internal/courses/{id}/recipients")
  RecipientList recipients(@PathVariable UUID id) {
    access.requireCourse(id);
    return new RecipientList(courses.recipientIds(id));
  }

  @GetMapping("/internal/live-class/schedule")
  LiveClassScheduleInfo liveClassSchedule(
      @RequestParam UUID courseId,
      @RequestParam(required = false) UUID catalogSubjectId,
      @RequestParam(required = false) UUID subjectId,
      @RequestParam(required = false) UUID chapterId,
      @RequestParam UUID teacherId,
      @RequestParam(required = false) UUID batchId,
      @RequestParam UUID actorId) {
    return liveClassScheduling.validate(courseId, catalogSubjectId, subjectId, chapterId, teacherId, actorId);
  }

  @GetMapping("/internal/students/{id}/batch-ids")
  IdList studentBatchIds(@PathVariable UUID id) {
    return new IdList(liveClassScheduling.studentBatchIds(id));
  }

  @GetMapping("/internal/batches/{id}/student-ids")
  IdList batchStudentIds(@PathVariable UUID id) {
    return new IdList(liveClassScheduling.batchStudentIds(id));
  }

  @GetMapping("/internal/batches/{id}")
  BatchInfo batch(@PathVariable UUID id) {
    return liveClassScheduling.batchInfo(id);
  }
}
