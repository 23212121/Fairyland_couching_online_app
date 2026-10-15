package com.fairyland.academic.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public final class RegistrationDtos {
  private RegistrationDtos() {}

  public record RegistrationRequest(
      String fullName,
      LocalDate dateOfBirth,
      String gender,
      String email,
      String phone,
      String alternatePhone,
      String parentName,
      String parentPhone,
      String parentEmail,
      String address,
      String state,
      String city,
      String pinCode,
      String institute,
      String className,
      String board,
      String schoolName,
      String academicSession,
      List<String> subjects,
      String previousQualification,
      String courseName,
      String batchName,
      UUID teacherId,
      LocalDate admissionDate,
      LocalDate courseStart,
      LocalDate courseEnd,
      BigDecimal totalFee,
      String discountType,
      BigDecimal discountValue,
      BigDecimal amountReceived,
      String paymentStatus,
      String enrollmentStatus,
      String username,
      String password,
      String confirmPassword,
      String accountStatus) {}

  public record TeacherOption(UUID id, String fullName) {}

  public record RegistrationOptions(
      List<String> institutes,
      List<String> classes,
      List<String> boards,
      List<String> sessions,
      List<String> subjects,
      List<String> courses,
      List<String> batches,
      List<TeacherOption> teachers,
      List<String> states,
      Map<String, List<String>> cities,
      List<String> genders,
      List<String> paymentStatuses,
      List<String> enrollmentStatuses,
      List<String> accountStatuses,
      List<String> discountTypes) {}

  public record StudentUpdateRequest(
      String fullName,
      String phone,
      String className,
      String board,
      String parentName,
      String parentPhone,
      String academicSession,
      String enrollmentStatus,
      String accountStatus) {}

  public record RegistrationView(
      UUID id,
      UUID userId,
      String studentCode,
      String username,
      String signInEmail,
      String fullName,
      LocalDate dateOfBirth,
      String gender,
      String email,
      String phone,
      String alternatePhone,
      String parentName,
      String parentPhone,
      String parentEmail,
      String address,
      String state,
      String city,
      String pinCode,
      boolean hasPhoto,
      String institute,
      String className,
      String board,
      String schoolName,
      String academicSession,
      List<String> subjects,
      String previousQualification,
      String courseName,
      String batchName,
      UUID teacherId,
      String teacherName,
      LocalDate admissionDate,
      LocalDate courseStart,
      LocalDate courseEnd,
      BigDecimal totalFee,
      String discountType,
      BigDecimal discountValue,
      BigDecimal netFee,
      BigDecimal amountReceived,
      BigDecimal outstanding,
      String paymentStatus,
      String enrollmentStatus,
      String accountStatus,
      String smsFrom,
      String smsTo,
      String smsBody,
      String smsStatus) {}
}
