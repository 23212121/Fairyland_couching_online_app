package com.fairyland.academic.web;

import com.fairyland.academic.dto.CatalogDtos.BulkLessonsRequest;
import com.fairyland.academic.dto.CatalogDtos.CatalogCourseCard;
import com.fairyland.academic.dto.CatalogDtos.CatalogCourseDetail;
import com.fairyland.academic.dto.CatalogDtos.CatalogStats;
import com.fairyland.academic.dto.CatalogDtos.ChapterView;
import com.fairyland.academic.dto.CatalogDtos.CourseSubjectView;
import com.fairyland.academic.dto.CatalogDtos.SubjectManagementView;
import com.fairyland.academic.dto.CatalogDtos.CreateCatalogCourseRequest;
import com.fairyland.academic.dto.CatalogDtos.CreateLessonRequest;
import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.CatalogDtos.PlayView;
import com.fairyland.academic.dto.CatalogDtos.ProgressRequest;
import com.fairyland.academic.dto.CatalogDtos.PurchaseRow;
import com.fairyland.academic.dto.CatalogDtos.SubjectView;
import com.fairyland.academic.dto.CatalogDtos.UpsertChapterRequest;
import com.fairyland.academic.dto.CatalogDtos.UpsertCourseSubjectRequest;
import com.fairyland.academic.dto.CatalogDtos.UpsertSubjectRequest;
import com.fairyland.academic.dto.LiveClassScheduleDtos.ScheduleOptions;
import com.fairyland.academic.service.CatalogService;
import com.fairyland.academic.service.LiveClassSchedulingService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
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
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/catalog")
public class CatalogController {
  private final CatalogService catalog;
  private final LiveClassSchedulingService liveClassScheduling;

  public CatalogController(CatalogService catalog, LiveClassSchedulingService liveClassScheduling) {
    this.catalog = catalog;
    this.liveClassScheduling = liveClassScheduling;
  }

  @GetMapping("/live-class-options")
  public ScheduleOptions liveClassOptions(HttpServletRequest request) {
    return liveClassScheduling.options(CurrentUsers.require(request));
  }

  @GetMapping("/stats")
  public CatalogStats stats(HttpServletRequest request) {
    return catalog.stats(CurrentUsers.require(request));
  }

  @GetMapping("/subjects")
  public List<SubjectView> subjects(HttpServletRequest request) {
    return catalog.listSubjects(CurrentUsers.require(request));
  }

  @PostMapping("/subjects")
  public SubjectView createSubject(@Valid @RequestBody UpsertSubjectRequest body, HttpServletRequest request) {
    return catalog.createSubject(CurrentUsers.require(request), body);
  }

  @PutMapping("/subjects/{id}")
  public SubjectView updateSubject(
      @PathVariable UUID id, @Valid @RequestBody UpsertSubjectRequest body, HttpServletRequest request) {
    return catalog.updateSubject(CurrentUsers.require(request), id, body);
  }

  @GetMapping({"/explore", "/search"})
  public List<CatalogCourseCard> explore(
      @RequestParam(required = false) UUID subjectId,
      @RequestParam(required = false) String q,
      HttpServletRequest request) {
    return catalog.explore(CurrentUsers.require(request), subjectId, q);
  }

  @GetMapping({"/my-learning", "/my-courses"})
  public List<CatalogCourseCard> myLearning(HttpServletRequest request) {
    return catalog.myLearning(CurrentUsers.require(request));
  }

  @PostMapping("/courses")
  public CatalogCourseCard createCourse(@Valid @RequestBody CreateCatalogCourseRequest body, HttpServletRequest request) {
    return catalog.createCourse(CurrentUsers.require(request), body);
  }

  @GetMapping("/courses/{id}")
  public CatalogCourseDetail course(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.courseDetail(CurrentUsers.require(request), id);
  }

  @PostMapping("/courses/{id}/approve")
  public CatalogCourseCard approve(@PathVariable UUID id, @RequestParam(defaultValue = "true") boolean approve, HttpServletRequest request) {
    return catalog.approve(CurrentUsers.require(request), id, approve);
  }

  @GetMapping("/course-subjects")
  public List<SubjectManagementView> managedSubjects(HttpServletRequest request) {
    return catalog.listManagedSubjects(CurrentUsers.require(request));
  }

  @GetMapping("/course-subjects/{id}")
  public SubjectManagementView managedSubject(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.getManagedSubject(CurrentUsers.require(request), id);
  }

  @GetMapping("/courses/{id}/subjects")
  public List<CourseSubjectView> courseSubjects(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.listCourseSubjects(CurrentUsers.require(request), id);
  }

  @PostMapping("/courses/{id}/subjects")
  public CourseSubjectView addCourseSubject(
      @PathVariable UUID id, @Valid @RequestBody UpsertCourseSubjectRequest body, HttpServletRequest request) {
    return catalog.addCourseSubject(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/course-subjects/{id}")
  public CourseSubjectView updateCourseSubject(
      @PathVariable UUID id, @Valid @RequestBody UpsertCourseSubjectRequest body, HttpServletRequest request) {
    return catalog.updateCourseSubject(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/course-subjects/{id}/image")
  public SubjectManagementView uploadCourseSubjectImage(
      @PathVariable UUID id, @RequestPart("image") MultipartFile image, HttpServletRequest request) {
    return catalog.attachSubjectImage(CurrentUsers.require(request), id, image);
  }

  @DeleteMapping("/course-subjects/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteCourseSubject(@PathVariable UUID id, HttpServletRequest request) {
    catalog.deleteCourseSubject(CurrentUsers.require(request), id);
  }

  @PostMapping("/courses/{id}/chapters")
  public ChapterView addChapter(
      @PathVariable UUID id, @Valid @RequestBody UpsertChapterRequest body, HttpServletRequest request) {
    return catalog.addChapter(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/chapters/{id}")
  public ChapterView updateChapter(
      @PathVariable UUID id, @Valid @RequestBody UpsertChapterRequest body, HttpServletRequest request) {
    return catalog.updateChapter(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/chapters/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteChapter(@PathVariable UUID id, HttpServletRequest request) {
    catalog.deleteChapter(CurrentUsers.require(request), id);
  }

  @PostMapping("/courses/{id}/lessons")
  public LessonView addLesson(
      @PathVariable UUID id, @Valid @RequestBody CreateLessonRequest body, HttpServletRequest request) {
    return catalog.addLesson(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/courses/{id}/lessons/bulk")
  public List<LessonView> bulk(
      @PathVariable UUID id, @Valid @RequestBody BulkLessonsRequest body, HttpServletRequest request) {
    return catalog.bulkLessons(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/courses/{id}/lessons/upload")
  public LessonView upload(
      @PathVariable UUID id,
      @RequestParam(required = false) UUID chapterId,
      @RequestParam(required = false) String title,
      @RequestParam(required = false) String description,
      @RequestParam(required = false) String thumbnailUrl,
      @RequestParam(defaultValue = "false") boolean preview,
      @RequestParam(defaultValue = "true") boolean publish,
      @RequestPart("file") MultipartFile file,
      @RequestPart(value = "thumbnail", required = false) MultipartFile thumbnail,
      HttpServletRequest request) {
    return catalog.uploadLesson(
        CurrentUsers.require(request), id, chapterId, title, description, thumbnailUrl, preview, publish, file, thumbnail);
  }

  @PutMapping("/lessons/{id}")
  public LessonView updateLesson(
      @PathVariable UUID id, @Valid @RequestBody CreateLessonRequest body, HttpServletRequest request) {
    return catalog.updateLesson(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/lessons/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteLesson(@PathVariable UUID id, HttpServletRequest request) {
    catalog.deleteLesson(CurrentUsers.require(request), id);
  }

  @PostMapping("/lessons/{id}/thumbnail")
  public LessonView uploadLessonThumbnail(
      @PathVariable UUID id, @RequestPart("thumbnail") MultipartFile thumbnail, HttpServletRequest request) {
    return catalog.attachLessonThumbnail(CurrentUsers.require(request), id, thumbnail);
  }

  @GetMapping("/lessons/{id}/play")
  public PlayView play(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.play(CurrentUsers.require(request), id);
  }

  @PostMapping("/lessons/{id}/progress")
  public LessonView progress(
      @PathVariable UUID id, @RequestBody ProgressRequest body, HttpServletRequest request) {
    return catalog.saveProgress(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/purchases")
  public List<PurchaseRow> purchases(@RequestParam(required = false) UUID courseId, HttpServletRequest request) {
    return catalog.purchases(CurrentUsers.require(request), courseId);
  }
}
