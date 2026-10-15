package com.fairyland.common.security;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class JwtServiceTest {
  @Test
  void roundTripKeepsRoleAndName() {
    JwtService jwt = new JwtService(new FairylandProperties());
    UUID id = UUID.randomUUID();
    String token = jwt.generateAccessToken(id, Role.STUDENT, "asha@fairyland.local", "Asha");
    AuthenticatedUser user = jwt.parse(token);
    assertEquals(id, user.id());
    assertEquals(Role.STUDENT, user.role());
    assertEquals("Asha", user.fullName());
    assertEquals("asha@fairyland.local", user.email());
  }

  @Test
  void rejectsTamperedToken() {
    JwtService jwt = new JwtService(new FairylandProperties());
    String token = jwt.generateAccessToken(UUID.randomUUID(), Role.ADMIN, "a@b.co", "Admin");
    assertThrows(ApiException.class, () -> jwt.parse(token + "x"));
  }
}
