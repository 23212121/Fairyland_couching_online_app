package com.fairyland.web;

import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AuthHeaders;
import com.fairyland.common.security.AuthenticatedUser;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;

public final class CurrentUsers {
  private CurrentUsers() {}

  public static AuthenticatedUser require(HttpServletRequest request) {
    Object value = request.getAttribute(AuthHeaders.USER_ATTR);
    if (value instanceof AuthenticatedUser user) {
      return user;
    }
    throw new ApiException(HttpStatus.UNAUTHORIZED, "Sign in required");
  }
}
