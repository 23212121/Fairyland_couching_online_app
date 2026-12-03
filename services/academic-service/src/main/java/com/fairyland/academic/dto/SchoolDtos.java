package com.fairyland.academic.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class SchoolDtos {
  private SchoolDtos() {}

  public record SubjectRequest(@NotBlank String subjectName, @NotBlank String className) {}

  public record SubjectView(UUID id, UUID teacherId, String subjectName, String className) {}

  public record PeriodRequest(
      @NotBlank String subjectName,
      @NotBlank String className,
      @NotBlank String startTime,
      @NotBlank String endTime,
      String sectionName,
      String days,
      String room) {}

  public record PeriodView(
      UUID id,
      UUID teacherId,
      String teacherName,
      String subjectName,
      String className,
      String sectionName,
      String startTime,
      String endTime,
      String days,
      String room,
      String status,
      int durationMinutes) {}

  public record AttendanceRequest(@NotNull LocalDate day, boolean present) {}

  public record AttendanceView(UUID id, UUID personId, LocalDate day, boolean present) {}

  public record PerformanceRequest(@NotBlank String note, @NotNull @Min(1) @Max(5) Integer rating) {}

  public record PerformanceView(UUID id, UUID personId, String note, int rating, Instant createdAt) {}

  public record MoneyRequest(@NotBlank String month, @NotNull @DecimalMin("0.0") BigDecimal amount, boolean paid) {}

  public record SalaryView(UUID id, UUID personId, String month, BigDecimal amount, boolean paid) {}

  public record ClassRequest(@NotBlank String className) {}

  public record ClassView(UUID id, UUID studentId, String className) {}

  public record StudentClassAssignmentView(UUID id, UUID studentId, String studentName, String className) {}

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
      String teacherCode,
      String fullName,
      String phone,
      String qualification,
      String highestQualification,
      LocalDate joiningDate,
      LocalDate endDate,
      String contractType,
      UUID userId,
      String loginEmail) {}

  public record LinkTeacherUserRequest(@NotNull UUID userId) {}

  public record AdmissionRequest(
      @NotBlank String fullName,
      @NotBlank String phone,
      @NotBlank String className,
      @NotNull LocalDate admissionDate,
      @NotBlank String parentName,
      @NotBlank String parentPhone) {}

  public record AdmissionView(
      UUID id,
      String admissionCode,
      String fullName,
      String phone,
      String className,
      LocalDate admissionDate,
      String parentName,
      String parentPhone) {}

  public record RightView(UUID id, String menuKey, String menuName, int assigned) {}

  public record RightRequest(@NotNull @Min(0) @Max(1) Integer assigned) {}

  public record DashboardView(
      DashboardCounts counts,
      DashboardSummary summary,
      String schoolName,
      String academicYear,
      LocalDate dashboardDate,
      DashboardAttendance studentAttendance,
      DashboardAttendance teacherAttendance,
      DashboardFees fees,
      DashboardExams exams,
      List<DashboardTimetableRow> timetable,
      TeacherDashboard teacher) {}

  public record TeacherSectionStudentBar(String className, String sectionName, int students) {}

  public record TeacherDashboard(
      int totalStudents,
      int presentCount,
      int absentCount,
      int pendingCount,
      int presentPercent,
      int workingMinutes,
      String workingHours,
      String clockInTime,
      String clockOutTime,
      boolean clockedIn,
      int assignedClassesToday,
      int assignedClassMinutes,
      String assignedClassHours,
      boolean extraClassAssigned,
      int extraClassCount,
      String extraClassLabel,
      List<TeacherSectionStudentBar> sectionStudents) {}

  public record DashboardCounts(int students, int teachers, int admissions, int classes) {}

  public record DashboardSummary(
      int totalStudents,
      int totalTeachers,
      int todayStudentAttendancePercent,
      int todayTeacherAttendancePercent,
      BigDecimal totalFeesCollected,
      BigDecimal pendingFeesAmount) {}

  public record DashboardAttendance(
      int presentPercent,
      int absentPercent,
      int leavePercent,
      int pendingPercent,
      int enrolledStudents,
      int presentCount,
      int absentCount,
      int leaveCount,
      int pendingCount,
      int markedToday) {}

  public record DashboardFees(
      BigDecimal totalFees,
      BigDecimal paid,
      BigDecimal overdue,
      BigDecimal pending,
      int paidPercent,
      int pendingPercent,
      BigDecimal fullPaidAmount,
      BigDecimal partialPaidAmount,
      BigDecimal pendingFeesAmount,
      int fullPaidPercent,
      int partialPaidPercent,
      int pendingFeesPercent,
      int fullPaidStudents,
      int partialPaidStudents,
      int pendingStudents,
      BigDecimal overdueFeesAmount,
      int overdueFeesPercent,
      int overdueStudents,
      int totalFeeAccounts) {}

  public record DashboardExams(int averageScorePercent, int passRatePercent, int failedPercent, List<DashboardSubjectBar> recentExams) {}

  public record DashboardSubjectBar(String subject, int barOne, int barTwo, int barThree) {}

  public record DashboardTimetableRow(
      String timeLabel, String monday, String tuesday, String wednesday, String thursday, String friday, boolean lunchBreak) {}
}
