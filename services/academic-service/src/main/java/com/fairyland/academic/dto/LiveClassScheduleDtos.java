package com.fairyland.academic.dto;

import java.util.List;
import java.util.UUID;

public final class LiveClassScheduleDtos {
  private LiveClassScheduleDtos() {}

  public record OptionCourse(
      UUID id,
      String title,
      UUID catalogSubjectId,
      String catalogSubjectTitle) {}

  public record OptionSubject(UUID id, String title, UUID courseId) {}

  public record OptionChapter(UUID id, String title, UUID subjectId, UUID courseId) {}

  public record OptionTeacher(
      UUID id,
      String fullName,
      List<UUID> courseIds,
      List<UUID> catalogSubjectIds) {}

  public record OptionBatch(
      UUID id,
      String title,
      String className,
      List<UUID> courseIds) {}

  public record ScheduleOptions(
      List<OptionCourse> courses,
      List<OptionSubject> subjects,
      List<OptionTeacher> teachers,
      List<OptionBatch> batches,
      UUID teacherId,
      String teacherName,
      List<OptionChapter> chapters) {}
}
