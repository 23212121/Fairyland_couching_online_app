package com.fairyland.academic.dto;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

public final class StudentManagementDtos {
  private StudentManagementDtos() {}

  public record Summary(
      long totalStudents,
      long activeStudents,
      BigDecimal pendingFees,
      int feesCollectedPercent,
      long pendingAdmission,
      long feeDueStudents) {}

  public record StudentRow(
      UUID id,
      UUID userId,
      String studentCode,
      String fullName,
      String className,
      String section,
      String parentName,
      String parentPhone,
      String phone,
      String email,
      String paymentStatus,
      BigDecimal totalFee,
      BigDecimal amountPaid,
      BigDecimal amountDue,
      int attendancePercent,
      String enrollmentStatus,
      String academicSession) {}

  public record PageResult(List<StudentRow> items, long totalElements, int page, int size, int totalPages) {}

  public record FilterOptions(List<String> academicSessions, List<String> classes, List<String> sections, List<String> feeStatuses, List<String> enrollmentStatuses) {}
}
