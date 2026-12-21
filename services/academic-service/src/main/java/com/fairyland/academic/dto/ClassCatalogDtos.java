package com.fairyland.academic.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class ClassCatalogDtos {
  private ClassCatalogDtos() {}

  public record DashboardView(
      int totalClasses,
      int totalStudents,
      int classTeachers,
      int subjects,
      List<ClassStudentBar> classStudentCounts,
      List<IncompleteAssignmentRow> incompleteAssignments,
      List<RecentClassRow> recentClasses) {}

  public record ClassStudentBar(String className, int students) {}

  public record IncompleteAssignmentRow(String className, String sectionName, String detail) {}

  public record RecentClassRow(UUID id, String name, String academicYear, Instant updatedAt) {}

  public record GradeClassRequest(
      @NotBlank String academicYear,
      @NotBlank String name,
      @NotBlank String code,
      String description,
      @NotNull @Min(1) @Max(5000) Integer maxStudents,
      @NotBlank String status,
      List<String> sectionNames) {}

  public record GradeClassView(
      UUID id,
      String academicYear,
      String name,
      String code,
      String description,
      int maxStudents,
      String status,
      int sectionCount,
      String sectionLabels,
      int studentCount,
      int classTeacherCount,
      int teacherCount,
      Instant createdAt,
      Instant updatedAt) {}

  public record CopyClassRequest(
      @NotBlank String academicYear,
      String code,
      String name,
      boolean copySubjectTeachers) {}

  public record SectionRequest(
      @NotBlank String name,
      String displayName,
      String scheduleSummary,
      String scheduleDays,
      String description,
      String room,
      @NotNull @Min(1) @Max(500) Integer maxCapacity,
      UUID classTeacherId,
      @NotBlank String status) {}

  public record SectionView(
      UUID id,
      UUID classId,
      String className,
      String academicYear,
      String name,
      String displayName,
      String scheduleSummary,
      String scheduleDays,
      String description,
      String room,
      int maxCapacity,
      int studentCount,
      UUID classTeacherId,
      String classTeacherName,
      String status,
      List<SubjectTeacherLine> subjectTeachers,
      List<UUID> batchTeacherIds,
      List<String> batchTeacherNames) {}

  public record BatchSubjectLine(
      UUID subjectId, String subjectName, UUID teacherId, String teacherName, String startTime, String endTime) {}

  public record MyBatchView(
      UUID id,
      UUID classId,
      String className,
      String academicYear,
      String name,
      String displayName,
      String scheduleSummary,
      String scheduleDays,
      String description,
      int studentCount,
      int subjectCount,
      String status,
      List<BatchSubjectLine> subjects) {}

  public record SubjectTeacherLine(
      String subjectName, UUID teacherId, String teacherName, String startTime, String endTime) {}

  public record SubjectRequest(
      @NotBlank String subjectName,
      String subjectCode,
      String subjectType,
      @NotNull @Min(1) @Max(40) Integer weeklyPeriods,
      @Min(10) @Max(180) Integer durationMinutes,
      UUID defaultTeacherId,
      String description,
      @NotNull @Min(1) @Max(1000) Integer maxMarks,
      @NotNull @Min(0) @Max(1000) Integer passMarks,
      boolean compulsory,
      List<UUID> sectionIds,
      List<String> chapters) {}

  public record SubjectChapterView(UUID id, String title, int sortOrder) {}

  public record SubjectChapterTitleRequest(@NotBlank String title) {}

  public record SubjectTitlePatchRequest(@NotBlank String subjectName) {}

  public record SubjectView(
      UUID id,
      UUID classId,
      String className,
      String academicYear,
      String subjectName,
      String subjectCode,
      String subjectType,
      int weeklyPeriods,
      int durationMinutes,
      int weeklyMinutes,
      UUID defaultTeacherId,
      String teacherName,
      String description,
      int maxMarks,
      int passMarks,
      boolean compulsory,
      UUID subjectId,
      String publicId,
      List<SubjectChapterView> chapters) {}

  public record AssignStudentSubjectsRequest(@NotNull List<UUID> subjectIds, UUID sectionId) {}

  public record ExtraClassRequest(
      @NotNull UUID classId,
      UUID subjectId,
      @NotNull UUID teacherId,
      @NotBlank String purpose,
      @NotBlank String sessionDate,
      @NotBlank String startTime,
      @NotBlank String endTime,
      String room,
      boolean selectAllStudents,
      List<UUID> studentUserIds,
      boolean notifyStudents,
      boolean notifyParents,
      String notes) {}

  public record ExtraClassRescheduleRequest(
      @NotBlank String sessionDate,
      @NotBlank String startTime,
      @NotBlank String endTime,
      String room) {}

  public record ExtraClassAttendanceMark(UUID studentUserId, boolean present) {}

  public record ExtraClassStudentView(UUID studentUserId, String studentName, String studentCode, boolean present) {}

  public record ExtraClassView(
      UUID id,
      UUID classId,
      String className,
      UUID subjectId,
      String subjectName,
      UUID teacherId,
      String teacherName,
      String purpose,
      String sessionDate,
      String startTime,
      String endTime,
      String room,
      String status,
      boolean selectAllStudents,
      boolean notifyStudents,
      boolean notifyParents,
      String notes,
      boolean conflict,
      String conflictDetail,
      int studentCount,
      List<ExtraClassStudentView> students) {}

  public record AssignSubjectTeacherRequest(@NotNull UUID subjectId, @NotNull UUID teacherId) {}

  public record EnrollStudentRequest(@NotNull UUID studentUserId) {}

  /** Admin assigns multiple teachers and/or students to a batch (section). */
  public record AssignBatchMembersRequest(
      List<UUID> teacherIds,
      List<UUID> studentUserIds,
      List<String> studentPhones) {}

  public record BatchAssignmentView(
      UUID sectionId,
      UUID classTeacherId,
      String classTeacherName,
      List<UUID> teacherIds,
      List<String> teacherNames,
      List<UUID> studentUserIds) {}

  public record AssignBatchMembersResponse(
      int teachersAssigned, int studentsEnrolled, List<String> unknownPhones) {}

  public record TransferStudentRequest(@NotNull UUID toSectionId) {}

  public record PromoteStudentRequest(@NotNull UUID toClassId, UUID toSectionId) {}

  public record EnrollmentView(
      UUID id,
      UUID sectionId,
      UUID studentUserId,
      String studentName,
      String status,
      String sectionLabel,
      String className) {}

  public record ClassEnrollmentRow(
      UUID id,
      UUID sectionId,
      String sectionName,
      UUID studentUserId,
      String studentName,
      String studentCode,
      String status,
      String academicYear,
      String className) {}

  public record PagedClassEnrollments(
      List<ClassEnrollmentRow> content,
      int page,
      int size,
      long totalElements,
      int totalPages) {}

  public record TeacherOption(UUID id, String fullName, String email) {}

  public record TeacherRosterStats(int allTeachers, int assigned, int availableForAllocation, int conflicts) {}

  public record TeacherRosterRow(
      UUID teacherUserId,
      String fullName,
      String email,
      String teacherCode,
      String primarySubject,
      String classSections,
      int assignedClassCount,
      String days,
      String classTiming,
      String availability,
      String assignmentStatus,
      boolean hasConflict,
      String qualification) {}

  public record PagedTeacherRoster(TeacherRosterStats stats, List<TeacherRosterRow> content, int page, int size, long totalElements, int totalPages) {}

  public record ScheduleConflictCheck(
      @NotNull UUID teacherId,
      @NotBlank String startTime,
      @NotBlank String endTime,
      UUID excludePeriodId) {}

  public record ScheduleConflictResult(boolean conflict, String message, String overlappingClass, String overlappingTime) {}
}
