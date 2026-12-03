package com.fairyland.academic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class SchoolOpsDtos {
  private SchoolOpsDtos() {}

  public record HomeworkRequest(
      @NotNull UUID classId,
      UUID sectionId,
      UUID subjectId,
      @NotBlank String title,
      String instructions,
      Instant dueAt) {}

  public record HomeworkSubmitRequest(@NotBlank String answerText) {}

  public record HomeworkGradeRequest(@NotNull Integer marks, String remarks) {}

  public record HomeworkView(
      UUID id,
      UUID classId,
      String className,
      UUID sectionId,
      String sectionName,
      UUID subjectId,
      String subjectName,
      UUID teacherId,
      String teacherName,
      String title,
      String instructions,
      Instant dueAt,
      String status,
      Instant createdAt,
      long submittedCount,
      long pendingCount,
      String myStatus,
      String myAnswer,
      Integer myMarks,
      String myRemarks) {}

  public record SubmissionView(
      UUID id,
      UUID homeworkId,
      UUID studentUserId,
      String studentName,
      String answerText,
      String status,
      Integer marks,
      String remarks,
      Instant submittedAt) {}

  public record EventRequest(
      @NotBlank String title,
      @NotNull LocalDate eventDate,
      String eventType,
      String audience,
      String description) {}

  public record EventView(
      UUID id,
      String title,
      LocalDate eventDate,
      String eventType,
      String audience,
      String description,
      UUID createdBy) {}

  public record StudentStatusRequest(@NotBlank String status) {}

  public record StudentProfile(
      UUID id,
      UUID userId,
      String studentCode,
      String fullName,
      String email,
      String phone,
      String gender,
      LocalDate dateOfBirth,
      String address,
      String city,
      String stateName,
      String pinCode,
      String accountStatus,
      String parentName,
      String parentPhone,
      String parentEmail,
      String className,
      String section,
      String academicSession,
      String enrollmentStatus,
      String catalogClassName,
      String catalogSectionName,
      UUID catalogEnrollmentId,
      String paymentStatus,
      BigDecimal totalFee,
      BigDecimal amountPaid,
      BigDecimal amountDue,
      int attendancePercent,
      List<AttendanceLine> attendance,
      List<PerformanceLine> performance,
      List<FeeLine> fees) {}

  public record AttendanceLine(LocalDate day, boolean present) {}

  public record PerformanceLine(UUID id, String note, Instant createdAt) {}

  public record FeeLine(UUID id, String month, BigDecimal amount, boolean paid) {}
}
