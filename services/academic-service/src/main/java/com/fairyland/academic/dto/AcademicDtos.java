package com.fairyland.academic.dto;

import com.fairyland.academic.domain.Audience;
import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class AcademicDtos {
  private AcademicDtos() {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record UpsertCourseRequest(
      @NotBlank String title,
      String description,
      @NotNull BigDecimal priceInr,
      @NotNull Instant startAt,
      @NotNull Instant endAt,
      boolean published,
      Boolean free,
      Boolean discountEnabled,
      BigDecimal discountedPriceInr,
      Boolean lifetime,
      Integer validityMonths,
      Integer validityDays,
      String className,
      String sectionName,
      String subjectCode,
      UUID assignedTeacherId,
      List<PricingPlanRequest> pricingPlans,
      String bannerUrl,
      String language,
      String objectives,
      Integer liveClassesPerWeek,
      Integer lectureCount,
      String durationLabel,
      String teacherDisplayName,
      UUID catalogSectionId,
      List<UUID> assignedTeacherIds) {}

  public record PricingPlanRequest(
      String name,
      @NotNull BigDecimal amountInr,
      @NotNull Integer validityDays,
      Boolean recommended) {}

  public record PricingPlanView(
      UUID id,
      String name,
      BigDecimal amountInr,
      int validityDays,
      boolean recommended) {}

  public record UpsertSubjectRequest(@NotBlank String title, String description) {}

  public record AssignTeacherRequest(@NotNull UUID teacherId, UUID subjectId) {}

  public record CreateFolderRequest(@NotBlank String name, UUID parentId) {}

  public record FolderResponse(UUID id, UUID parentId, String name, String bucket, String s3Location, Instant createdAt) {}

  public record LibraryResponse(
      UUID subjectId,
      UUID folderId,
      String name,
      String s3Location,
      boolean locked,
      List<FolderResponse> breadcrumbs,
      List<FolderResponse> folders,
      List<MaterialResponse> files) {}

  public record CreateAnnouncementRequest(
      @NotBlank String title,
      @NotBlank String body,
      @NotNull Audience audience,
      UUID courseId,
      UUID subjectId) {}

  public record TeacherAssignmentResponse(UUID id, UUID teacherId, UUID subjectId) {}

  public record MaterialResponse(
      UUID id,
      UUID subjectId,
      String title,
      String fileName,
      String contentType,
      long sizeBytes,
      String bucket,
      String s3Location,
      UUID folderId,
      String description,
      String coverS3Location,
      boolean hasCover,
      Instant createdAt) {}

  public record VideoLinkResponse(
      UUID id,
      String name,
      String description,
      String s3Location,
      boolean hasCover,
      long sizeBytes,
      String contentType) {}

  public record StorageStatusResponse(
      boolean connected,
      String bucket,
      String prefix,
      String backend,
      String message) {}

  public record PlayUrlResponse(
      String playUrl,
      String s3Location,
      String contentType,
      String title) {}

  public record VideoGroupResponse(
      String courseTitle,
      String subjectTitle,
      String folderName,
      List<VideoLinkResponse> videos) {}

  public record PortalVideoResponse(
      String source,
      UUID id,
      String title,
      String subtitle,
      String fileName,
      String contentType,
      long sizeBytes,
      Instant createdAt,
      String className,
      String sectionName,
      String subjectName,
      String visibility,
      String status,
      boolean preview,
      boolean entitled) {}

  public record PortalUploadMenuResponse(UUID menuId, String menuName) {}

  public record CoachingSubject(UUID id, String name, String className, String teacherName) {}

  public record CoachingSession(
      String id,
      String source,
      String title,
      String subjectName,
      String className,
      String sectionName,
      Instant startAt,
      Instant endAt,
      boolean joinable) {}

  public record CoachingHomeResponse(
      String className,
      String sectionName,
      int studentCount,
      int classesToday,
      boolean extraClassAssigned,
      List<CoachingSubject> subjects,
      List<CoachingSession> sessions) {}

  public record SubjectResponse(
      UUID id,
      UUID courseId,
      String title,
      String description,
      int sortOrder,
      boolean locked,
      List<MaterialResponse> materials) {}

  public record CourseSummary(
      UUID id,
      String title,
      String description,
      BigDecimal priceInr,
      Instant startAt,
      Instant endAt,
      boolean published,
      String access,
      boolean enrolled,
      String relation,
      boolean free,
      boolean lifetime,
      Integer validityDays,
      Long daysLeft,
      String className,
      String libraryGroup,
      List<PricingPlanView> plans,
      String bannerUrl,
      String teacherName,
      String subjectCode,
      Integer lectureCount,
      Integer liveClassesPerWeek,
      String durationLabel,
      BigDecimal listPriceInr,
      BigDecimal discountAmount,
      boolean discountEnabled,
      String enrollmentStatus,
      Instant activationDate,
      Instant expiryDate,
      String marketplaceTab) {}

  public record CourseLibraryResponse(
      List<CourseSummary> purchased,
      List<CourseSummary> free,
      List<CourseSummary> explore,
      List<CourseSummary> expired,
      List<CourseSummary> upcoming,
      List<CourseSummary> all) {}

  public record CourseDetail(
      UUID id,
      String title,
      String description,
      BigDecimal priceInr,
      Instant startAt,
      Instant endAt,
      boolean published,
      String access,
      boolean enrolled,
      String relation,
      List<SubjectResponse> subjects,
      List<TeacherAssignmentResponse> teachers,
      boolean free,
      boolean lifetime,
      boolean discountEnabled,
      BigDecimal listPriceInr,
      Integer validityMonths,
      Integer validityDays,
      Long daysLeft,
      String className,
      String sectionName,
      String subjectCode,
      UUID catalogSectionId,
      String libraryGroup,
      List<PricingPlanView> plans,
      String bannerUrl,
      String teacherName,
      Integer lectureCount,
      Integer liveClassesPerWeek,
      String durationLabel,
      String language,
      String objectives,
      boolean studyMaterialsIncluded,
      boolean assignmentsIncluded,
      BigDecimal discountAmount,
      String enrollmentStatus,
      Instant activationDate,
      Instant expiryDate,
      String marketplaceTab,
      List<String> learningPoints,
      String scheduleLabel) {}

  public record CoursePricingView(
      UUID courseId,
      String courseTitle,
      BigDecimal listPriceInr,
      BigDecimal discountAmount,
      BigDecimal payableInr,
      Integer validityDays,
      boolean free,
      boolean razorpayEnabled,
      boolean upiEnabled,
      String upiVpa,
      String merchantName,
      String paymentInstructions,
      List<String> paymentOptions,
      String renewalNote) {}

  public record EnrollmentView(
      UUID id,
      UUID courseId,
      String courseTitle,
      String enrollmentStatus,
      Instant purchaseDate,
      Instant activationDate,
      Instant expiryDate,
      Long daysRemaining,
      UUID paymentId,
      String bannerUrl,
      Integer lectureCount,
      String teacherName,
      boolean canRenew,
      boolean canContinue) {}

  public record MenuResponse(
      UUID id,
      UUID parentId,
      String name,
      String description,
      boolean showDescription,
      String className,
      String routePath,
      String pathLabel,
      int depth,
      String s3Location,
      boolean hasImage,
      int childCount,
      int fileCount,
      Instant createdAt) {}

  public record MenuUpdateRequest(String name, String description, String routePath) {}

  public record MenuFileResponse(
      UUID id,
      UUID menuId,
      String menuPath,
      String title,
      String description,
      String fileName,
      String contentType,
      String kind,
      long sizeBytes,
      String s3Location,
      boolean hasImage,
      Instant createdAt) {}

  public record SyllabusClassResponse(String className, List<MenuResponse> menus) {}

  public record MenuDetailResponse(
      MenuResponse menu,
      List<MenuResponse> breadcrumbs,
      List<MenuResponse> children,
      List<MenuFileResponse> files) {}

  public record MenuActivityResponse(
      UUID id,
      String menuPath,
      String fileTitle,
      String userName,
      String action,
      Instant createdAt) {}

  public record AnnouncementResponse(
      UUID id,
      String title,
      String body,
      Audience audience,
      UUID courseId,
      UUID subjectId,
      UUID createdBy,
      String createdByName,
      Instant createdAt) {}
}
