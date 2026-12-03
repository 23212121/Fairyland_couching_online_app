package com.fairyland.common.dto;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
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

  public record SubjectInfo(UUID id, UUID courseId, String title, String courseTitle, Instant courseStart, Instant courseEnd) {}

  public record AccessInfo(AccessState state, String courseTitle, Instant startAt, Instant endAt) {}

  public record UserInfo(UUID id, String email, String fullName, Role role, String publicId) {}

  public record UserLookupRequest(List<UUID> ids) {}

  public record ProvisionUserRequest(String fullName, String email, String phone, String password, boolean active) {}

  public record AccountUpdate(String fullName, String phone, Boolean active) {}

  public record AssignPublicIdRequest(String publicId) {}

  public record RecipientList(List<UUID> userIds) {}
}
