package com.fairyland.academic.dto;

import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.LmsDtos.ContentLibraryItemView;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.util.List;
import java.util.UUID;

public final class VideoUploadDtos {
  private VideoUploadDtos() {}

  public record InitiateRequest(
      @NotBlank String fileName,
      @Positive long fileSize,
      @NotBlank String contentType,
      UUID menuId,
      Boolean contentLibrary,
      String title,
      String description,
      UUID catalogSubjectId,
      UUID catalogCourseId,
      UUID catalogChapterId,
      Boolean preview,
      Boolean publish) {}

  public record InitiateResponse(
      UUID sessionId,
      String uploadId,
      String s3ObjectKey,
      String s3Bucket,
      long partSizeBytes,
      int totalParts,
      int parallelParts,
      int presignMinutes,
      int retryAttempts) {}

  public record PartUrlsRequest(
      @NotNull UUID sessionId,
      @NotEmpty List<Integer> partNumbers) {}

  public record PartUrlItem(int partNumber, String uploadUrl) {}

  public record PartUrlsResponse(UUID sessionId, List<PartUrlItem> parts) {}

  public record CompleteRequest(@NotNull UUID sessionId) {}

  public record CompleteResponse(
      UUID sessionId, MenuFileResponse video, ContentLibraryItemView contentLibrary, LessonView catalogLesson) {}

  public record ResumeRequest(@NotNull UUID sessionId, List<Integer> partNumbers) {}

  public record AbortRequest(@NotNull UUID sessionId) {}

  public record UploadStatusResponse(
      UUID sessionId,
      String status,
      int totalParts,
      int uploadedParts,
      List<Integer> missingParts,
      long uploadedBytes,
      long totalBytes,
      long partSizeBytes,
      int parallelParts,
      String fileName,
      UUID menuFileId) {}
}