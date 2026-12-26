package com.fairyland.academic.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class SchoolStudentDtos {
  private SchoolStudentDtos() {}

  public record PortalView(
      String studentName,
      ClassInfo classInfo,
      List<SubjectInfo> subjects,
      List<AttendanceDay> attendance,
      List<FeeRow> fees,
      List<PeriodRow> timetable,
      int homeworkOpen,
      int presentDays,
      int absentDays,
      int attendancePercent,
      String todayAttendance,
      PeriodRow nextClass,
      PeriodRow currentClass,
      List<HomeworkLite> homework,
      List<EventLite> events,
      List<EventLite> exams,
      List<ActivityItem> activities,
      List<NoticeItem> notices,
      List<LeaveRow> leave,
      List<CalendarItem> calendar,
      FeeSummary feeSummary,
      int unreadNotices) {}

  public record ClassInfo(
      UUID classId,
      String className,
      String academicYear,
      UUID sectionId,
      String sectionName,
      String room) {}

  public record SubjectInfo(UUID id, String subjectName, String subjectCode, String publicId, Integer weeklyPeriods) {}

  public record AttendanceDay(LocalDate day, boolean present, String status) {}

  public record FeeRow(String month, BigDecimal amount, boolean paid) {}

  public record FeeSummary(BigDecimal total, BigDecimal paid, BigDecimal pending, String nextDueMonth) {}

  public record PeriodRow(
      UUID id,
      String subjectName,
      String className,
      String sectionName,
      String startTime,
      String endTime,
      String days,
      String room,
      String teacherName,
      UUID teacherId,
      String status) {}

  public record HomeworkLite(
      UUID id,
      String title,
      String subjectName,
      String teacherName,
      Instant dueAt,
      String status,
      String myStatus,
      Integer myMarks,
      String myRemarks,
      String instructions) {}

  public record EventLite(UUID id, String title, LocalDate eventDate, String eventType, String description) {}

  public record ActivityItem(
      String id,
      String category,
      String title,
      String detail,
      String status,
      LocalDate day,
      Instant at,
      String link) {}

  public record NoticeItem(
      UUID id,
      String category,
      String title,
      String body,
      String link,
      boolean read,
      boolean archived,
      Instant createdAt) {}

  public record LeaveRow(
      UUID id,
      String leaveType,
      LocalDate fromDate,
      LocalDate toDate,
      String reason,
      String status,
      Instant createdAt) {}

  public record LeaveRequest(String leaveType, LocalDate fromDate, LocalDate toDate, String reason) {}

  public record CalendarItem(
      String id, String title, LocalDate day, String category, String status, String link) {}
}
