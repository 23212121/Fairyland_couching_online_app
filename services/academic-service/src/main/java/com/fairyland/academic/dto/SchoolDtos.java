package com.fairyland.academic.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public final class SchoolDtos {
  private SchoolDtos() {}

  public record SubjectRequest(@NotBlank String subjectName, @NotBlank String className) {}

  public record SubjectView(UUID id, UUID teacherId, String subjectName, String className) {}

  public record PeriodRequest(
      @NotBlank String subjectName,
      @NotBlank String className,
      @NotBlank String startTime,
      @NotBlank String endTime) {}

  public record PeriodView(UUID id, UUID teacherId, String subjectName, String className, String startTime, String endTime) {}

  public record AttendanceRequest(@NotNull LocalDate day, boolean present) {}

  public record AttendanceView(UUID id, UUID personId, LocalDate day, boolean present) {}

  public record PerformanceRequest(@NotBlank String note, @NotNull @Min(1) @Max(5) Integer rating) {}

  public record PerformanceView(UUID id, UUID personId, String note, int rating, Instant createdAt) {}

  public record MoneyRequest(@NotBlank String month, @NotNull @DecimalMin("0.0") BigDecimal amount, boolean paid) {}

  public record SalaryView(UUID id, UUID personId, String month, BigDecimal amount, boolean paid) {}

  public record ClassRequest(@NotBlank String className) {}

  public record ClassView(UUID id, UUID studentId, String className) {}

  public record FeeView(UUID id, UUID studentId, String month, BigDecimal amount, boolean paid) {}

  public record OnboardRequest(
      @NotBlank String fullName,
      @NotBlank String phone,
      @NotBlank String qualification,
      @NotBlank String highestQualification,
      @NotNull LocalDate joiningDate,
      LocalDate endDate,
      @NotBlank String contractType) {}

  public record OnboardView(
      UUID id,
      String fullName,
      String phone,
      String qualification,
      String highestQualification,
      LocalDate joiningDate,
      LocalDate endDate,
      String contractType) {}

  public record AdmissionRequest(
      @NotBlank String fullName,
      @NotBlank String phone,
      @NotBlank String className,
      @NotNull LocalDate admissionDate,
      @NotBlank String parentName,
      @NotBlank String parentPhone) {}

  public record AdmissionView(
      UUID id,
      String fullName,
      String phone,
      String className,
      LocalDate admissionDate,
      String parentName,
      String parentPhone) {}

  public record RightView(UUID id, String menuKey, String menuName, int assigned) {}

  public record RightRequest(@NotNull @Min(0) @Max(1) Integer assigned) {}
}
