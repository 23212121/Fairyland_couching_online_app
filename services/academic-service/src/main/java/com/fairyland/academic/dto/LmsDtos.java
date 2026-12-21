package com.fairyland.academic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class LmsDtos {
  private LmsDtos() {}

  public record ContentLibraryItemView(
      UUID id,
      String title,
      String description,
      String contentType,
      UUID catalogSubjectId,
      String topicLabel,
      String fileName,
      String contentMime,
      long sizeBytes,
      Integer durationSeconds,
      String status,
      UUID uploadedBy,
      Instant createdAt,
      Instant updatedAt) {}

  public record UpdateContentLibraryRequest(
      String title,
      String description,
      UUID catalogSubjectId,
      String topicLabel,
      String status) {}

  public record ContentPlayUrlResponse(UUID contentLibraryId, String playUrl) {}

  public record LearningPlanView(
      UUID id,
      String title,
      String description,
      UUID catalogSubjectId,
      UUID catalogCourseId,
      String status,
      int itemCount,
      Instant createdAt,
      Instant updatedAt) {}

  public record UpsertLearningPlanRequest(
      @NotBlank String title,
      String description,
      UUID catalogSubjectId,
      UUID catalogCourseId) {}

  public record PlanItemInput(
      @NotNull Integer sequenceNo,
      UUID contentLibraryId,
      UUID courseLessonId,
      @NotBlank String itemType,
      @NotBlank String title,
      Boolean mandatory) {}

  public record ReplacePlanItemsRequest(@NotEmpty List<PlanItemInput> items) {}

  public record PlanItemView(
      UUID id,
      int sequenceNo,
      UUID contentLibraryId,
      UUID courseLessonId,
      String itemType,
      String title,
      boolean mandatory,
      Instant availableFrom,
      Instant availableUntil) {}

  public record LearningPlanDetailView(
      UUID id,
      String title,
      String description,
      UUID catalogSubjectId,
      UUID catalogCourseId,
      String status,
      List<PlanItemView> items,
      Instant createdAt,
      Instant updatedAt) {}

  public record UpsertAssignmentRequest(
      @NotNull UUID planId,
      @NotBlank String title,
      UUID sectionId,
      UUID courseId,
      Instant startAt,
      Instant endAt) {}

  public record AssignmentMembersRequest(List<UUID> teacherIds, List<UUID> studentUserIds) {}

  public record LearningAssignmentView(
      UUID id,
      UUID planId,
      String planTitle,
      String title,
      UUID sectionId,
      UUID courseId,
      String status,
      Instant startAt,
      Instant endAt,
      Instant publishedAt,
      List<UUID> teacherIds,
      List<UUID> studentUserIds,
      Instant createdAt,
      Instant updatedAt) {}

  public record ProgressUpsertRequest(
      @NotNull UUID contentLibraryId,
      int positionSeconds,
      int watchedSeconds,
      int completionPercent,
      boolean completed) {}

  public record StudentPlanItemView(
      PlanItemView item,
      ContentLibraryItemView content,
      int completionPercent,
      boolean completed,
      int positionSeconds) {}

  public record StudentAssignmentView(
      UUID id,
      String title,
      String planTitle,
      Instant startAt,
      Instant endAt,
      List<StudentPlanItemView> items) {}
}