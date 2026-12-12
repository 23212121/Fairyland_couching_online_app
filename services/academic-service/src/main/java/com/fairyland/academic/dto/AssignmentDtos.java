package com.fairyland.academic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class AssignmentDtos {
  private AssignmentDtos() {}

  public record AssignmentRow(
      UUID id,
      UUID teacherId,
      String teacherName,
      String subjectName,
      String className,
      String sectionName,
      String days,
      String startTime,
      String endTime,
      int durationMinutes,
      String room,
      String status,
      UUID subjectId) {}

  public record AssignmentStats(
      int totalPeriods,
      int totalTeachers,
      int totalRooms,
      int substitutionsToday,
      int conflicts,
      String publishedStatus) {}

  public record TimetableCell(
      UUID id,
      String subjectName,
      String teacherName,
      String className,
      String sectionName,
      String room,
      String startTime,
      String endTime,
      String kind,
      boolean substitution,
      UUID subjectId) {}

  public record TimetableSlot(String label, String startTime, String endTime, List<TimetableCell> cellsByDay) {}

  public record TimetableView(
      AssignmentStats stats,
      List<String> days,
      List<TimetableSlot> slots,
      List<AssignmentRow> assignments) {}

  public record AssignRequest(
      @NotNull UUID teacherId,
      String subjectName,
      @NotBlank String className,
      String sectionName,
      String days,
      String startTime,
      String endTime,
      String room,
      UUID replacePeriodId,
      boolean confirmReplace,
      UUID otherTeacherId,
      String rescheduleStart,
      String rescheduleEnd,
      String rescheduleDays,
      UUID subjectId) {}

  public record ConflictBlock(
      UUID existingId,
      String teacherName,
      String existingClass,
      String existingSubject,
      String existingStart,
      String existingEnd,
      String existingDays,
      String proposedClass,
      String proposedSubject,
      String proposedStart,
      String proposedEnd,
      String proposedDays) {}

  public record AssignResult(boolean saved, AssignmentRow assignment, ConflictBlock conflict, String message) {}

  public record RescheduleRequest(
      @NotBlank String startTime,
      @NotBlank String endTime,
      String days,
      String room,
      boolean confirm) {}

  public record AvailableClassRow(
      String className,
      String sectionName,
      String subjectName,
      UUID classId,
      UUID sectionId,
      UUID subjectId,
      String suggestedStart,
      String suggestedEnd,
      boolean eligible) {}

  public record AssignmentRequestView(
      UUID id,
      UUID teacherId,
      String teacherName,
      String className,
      String sectionName,
      String subjectName,
      String startTime,
      String endTime,
      String days,
      String status,
      Instant requestedAt,
      String note) {}

  public record RequestAssignBody(
      @NotBlank String className,
      String sectionName,
      String subjectName,
      UUID subjectId,
      String startTime,
      String endTime,
      String days,
      String room) {}

  public record ReviewRequestBody(@NotBlank String decision, String note) {}

  public record SettingsView(
      boolean allowSelfAssign, boolean requireAdminApproval, int maxClassesPerTeacher, int maxHoursPerDay) {}

  public record SettingsUpdate(
      Boolean allowSelfAssign, Boolean requireAdminApproval, Integer maxClassesPerTeacher, Integer maxHoursPerDay) {}

  public record PerformanceRow(
      UUID id,
      UUID studentUserId,
      String studentName,
      String className,
      String sectionName,
      String subjectName,
      Integer attendancePercent,
      Integer testMarks,
      Integer testMax,
      String homeworkStatus,
      String performanceBand,
      String remarks,
      Instant updatedAt,
      UUID subjectId) {}

  public record PerformanceUpdate(
      @NotNull UUID studentUserId,
      @NotBlank String className,
      String sectionName,
      String subjectName,
      UUID subjectId,
      Integer attendancePercent,
      Integer testMarks,
      Integer testMax,
      String homeworkStatus,
      String performanceBand,
      String readingSkill,
      String writingSkill,
      String communicationSkill,
      String participation,
      String behaviour,
      String remarks,
      String improvementAreas,
      String recommendedActivities) {}

  public record PerformanceDetail(
      PerformanceRow summary,
      String readingSkill,
      String writingSkill,
      String communicationSkill,
      String participation,
      String behaviour,
      String improvementAreas,
      String recommendedActivities,
      List<HistoryRow> history) {}

  public record HistoryRow(
      UUID id, String fieldName, String previousValue, String newValue, String teacherName, Instant createdAt) {}
}
