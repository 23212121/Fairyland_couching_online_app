package com.fairyland.common.security;

import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import org.springframework.http.HttpStatus;

public final class AccessGuard {
  private AccessGuard() {}

  public static void requireAdmin(AuthenticatedUser user) {
    if (!user.role().isAdmin()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only an administrator can do that");
    }
  }

  public static void require(AuthenticatedUser user, Role... roles) {
    for (Role role : roles) {
      if (user.role() == role) {
        return;
      }
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "You cannot do that");
  }
}
