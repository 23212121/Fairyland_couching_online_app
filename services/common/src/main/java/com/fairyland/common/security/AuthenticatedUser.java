package com.fairyland.common.security;

import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import java.util.UUID;

public record AuthenticatedUser(UUID id, Role role, String email, String fullName, StudentType studentType) {
  public AuthenticatedUser(UUID id, Role role, String email, String fullName) {
    this(id, role, email, fullName, null);
  }

  public boolean isSchoolStudent() {
    return role == Role.STUDENT && studentType == StudentType.SCHOOL;
  }

  public boolean isCoachingStudent() {
    return role == Role.STUDENT && studentType != StudentType.SCHOOL;
  }
}
