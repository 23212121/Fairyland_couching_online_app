package com.fairyland.common.dto;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class InternalDtos {
  private InternalDtos() {}

  public record CourseInfo(
      UUID id,
      String title,
      BigDecimal priceInr,
      Instant startAt,
      Instant endAt,
      boolean published,
      boolean free) {}

  public record CourseQuote(
      UUID courseId,
      String title,
      boolean published,
      boolean free,
      Instant startAt,
      Instant endAt,
      UUID planId,
      String planName,
      BigDecimal amountInr,
      Integer validityDays) {}

  public record SubjectInfo(UUID id, UUID courseId, String title, String courseTitle, Instant courseStart, Instant courseEnd) {}

  /** School / coaching catalog subject (program batch subject). */
  public record GradeSubjectInfo(
      UUID subjectId,
      String publicId,
      String subjectCode,
      String subjectName,
      UUID classId,
      String className) {}

  public record AccessInfo(AccessState state, String courseTitle, Instant startAt, Instant endAt) {}

  public record UserInfo(UUID id, String email, String fullName, Role role, String publicId, StudentType studentType, String phone) {
    public UserInfo(UUID id, String email, String fullName, Role role, String publicId, StudentType studentType) {
      this(id, email, fullName, role, publicId, studentType, null);
    }

    public UserInfo(UUID id, String email, String fullName, Role role, String publicId) {
      this(id, email, fullName, role, publicId, null, null);
    }
  }

  public record UserLookupRequest(List<UUID> ids) {}

  public record ProvisionUserRequest(String fullName, String email, String phone, String password, boolean active) {}

  public record AccountUpdate(String fullName, String phone, Boolean active) {}

  public record AssignPublicIdRequest(String publicId) {}

  public record RecipientList(List<UUID> userIds) {}

  public record IdList(List<UUID> ids) {}

  public record ChatPerson(UUID userId, String fullName, boolean hasPhoto) {}

  public record ChatPeople(List<ChatPerson> people) {}

  public record ChatAllowed(boolean allowed) {}

  public record BatchInfo(UUID id, String title, String className) {}

  public record LiveClassScheduleInfo(
      UUID courseId,
      String courseTitle,
      UUID catalogSubjectId,
      String catalogSubjectTitle,
      UUID courseSubjectId,
      UUID teacherId,
      String teacherName,
      UUID batchId,
      String batchName,
      Instant courseStart,
      Instant courseEnd,
      boolean free,
      boolean published,
      UUID chapterId,
      String chapterTitle) {}
}
