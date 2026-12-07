package com.fairyland.common.security;

public final class AuthHeaders {
  public static final String USER_ID = "X-User-Id";
  public static final String USER_ROLE = "X-User-Role";
  public static final String USER_EMAIL = "X-User-Email";
  public static final String USER_NAME = "X-User-Name";
  public static final String STUDENT_TYPE = "X-Student-Type";
  public static final String INTERNAL = "X-Internal-Token";
  public static final String USER_ATTR = "fairyland.user";

  private AuthHeaders() {}
}
