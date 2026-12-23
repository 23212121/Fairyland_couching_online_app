package com.fairyland.academic.dto;

import com.fairyland.academic.dto.CatalogDtos.LessonView;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class CourseManagementDtos {
  private CourseManagementDtos() {}

  public record CourseManagementCard(
      UUID id,
      String title,
      String description,
      String bannerUrl,
      String subjectName,
      String batchName,
      String teacherName,
      int chapterCount,
      int videoCount,
      long studentCount,
      String status,
      boolean published,
      Instant createdAt) {}

  public record CourseOverview(
      UUID id,
      String title,
      String description,
      String bannerUrl,
      String subjectName,
      String batchName,
      String teacherDisplayName,
      Instant createdAt,
      String status,
      boolean published,
      String approvalStatus) {}

  public record CourseStatistics(
      long totalStudents,
      long totalTeachers,
      long totalChapters,
      long totalVideos,
      long completedVideoViews) {}

  public record CourseTeacherRow(
      UUID teacherId,
      String teacherName,
      String email,
      String subjectName,
      String batchName,
      long studentCount) {}

  public record CourseStudentRow(
      UUID studentUserId,
      String studentName,
      String email,
      String enrollmentStatus,
      Instant enrolledAt) {}

  public record CourseChapterSummary(
      UUID id,
      String title,
      String description,
      int sortOrder,
      int videoCount,
      List<LessonView> videos) {}
}