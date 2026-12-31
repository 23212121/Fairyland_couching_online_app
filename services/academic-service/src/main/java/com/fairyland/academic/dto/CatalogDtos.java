package com.fairyland.academic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class CatalogDtos {
  private CatalogDtos() {}

  public record UpsertSubjectRequest(@NotBlank String title, String description, String code, Boolean published) {}

  public record SubjectView(
      UUID id,
      String title,
      String description,
      String code,
      int sortOrder,
      boolean published,
      int courseCount,
      int videoCount) {}

  public record CreateCatalogCourseRequest(
      @NotNull UUID catalogSubjectId,
      @NotBlank String title,
      String description,
      BigDecimal priceInr,
      Integer validityDays,
      Boolean free,
      String bannerUrl,
      String teacherDisplayName,
      Boolean publish,
      List<UUID> teacherIds) {}

  public record UpsertCourseSubjectRequest(
      @NotBlank String title,
      String description,
      String imageUrl,
      Integer sortOrder,
      Boolean active,
      String code) {}

  public record CourseSubjectView(
      UUID id,
      UUID courseId,
      String title,
      String description,
      String imageUrl,
      int sortOrder,
      boolean active,
      List<ChapterView> chapters,
      String code) {}

  public record SubjectManagementView(
      UUID id,
      UUID courseId,
      String courseTitle,
      String title,
      String code,
      String description,
      String imageUrl,
      int sortOrder,
      boolean active,
      int chapterCount) {}

  public record UpsertChapterRequest(
      @NotBlank String title, String description, UUID subjectId, Integer sortOrder, Boolean active) {}

  public record CreateLessonRequest(
      UUID chapterId,
      @NotBlank String title,
      String description,
      String sourceType,
      String externalUrl,
      String thumbnailUrl,
      Integer durationSeconds,
      Integer sequenceNo,
      Boolean preview,
      Boolean publish) {}

  public record BulkLessonsRequest(@NotNull List<CreateLessonRequest> lessons) {}

  public record ProgressRequest(Integer positionSeconds, Boolean completed) {}

  public record LessonView(
      UUID id,
      UUID courseId,
      UUID chapterId,
      String title,
      String description,
      String sourceType,
      String thumbnailUrl,
      Integer durationSeconds,
      int sequenceNo,
      boolean preview,
      String status,
      Instant publishAt,
      boolean locked,
      Integer watchedSeconds,
      boolean completed) {}

  public record ChapterView(
      UUID id,
      UUID courseId,
      String title,
      String description,
      int sortOrder,
      int videoCount,
      List<LessonView> lessons,
      UUID subjectId,
      boolean active) {}

  public record CatalogCourseCard(
      UUID id,
      UUID catalogSubjectId,
      String catalogSubjectTitle,
      String title,
      String description,
      String bannerUrl,
      String teacherName,
      BigDecimal priceInr,
      Integer validityDays,
      int chapterCount,
      int videoCount,
      int durationSeconds,
      boolean published,
      String approvalStatus,
      boolean enrolled,
      boolean free,
      String access,
      int progressPercent,
      int completedVideos) {}

  public record CatalogCourseDetail(
      CatalogCourseCard card,
      List<ChapterView> chapters,
      List<LessonView> ungroupedLessons,
      String objectives,
      boolean entitled,
      int completedVideos,
      UUID continueLessonId,
      String continueLessonTitle,
      List<CourseSubjectView> subjects) {}

  public record PlayView(
      String playUrl,
      String sourceType,
      String title,
      boolean entitled,
      Integer durationSeconds,
      UUID courseId,
      UUID chapterId,
      String description,
      boolean completed,
      Integer watchedSeconds) {}

  public record CatalogStats(
      long subjects,
      long courses,
      long videos,
      long enrolledStudents,
      long pendingApprovals) {}

  public record PurchaseRow(
      UUID enrollmentId,
      UUID courseId,
      String courseTitle,
      UUID studentId,
      Instant enrolledAt,
      Instant expiresAt,
      String status) {}

  public record PortalLessonRow(
      UUID id,
      String title,
      String courseTitle,
      String chapterTitle,
      String subjectTitle,
      String className,
      String sectionName,
      String fileName,
      String contentType,
      Instant createdAt,
      String status,
      boolean preview,
      boolean entitled) {}
}
