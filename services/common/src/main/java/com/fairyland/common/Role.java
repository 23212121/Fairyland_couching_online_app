package com.fairyland.common;

public enum Role {
  SUPER_ADMIN,
  ADMIN,
  TEACHER,
  STUDENT;

  public boolean isAdmin() {
    return this == SUPER_ADMIN || this == ADMIN;
  }
}
