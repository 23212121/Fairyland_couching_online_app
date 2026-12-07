package com.fairyland.common.security;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import com.fairyland.common.api.ApiException;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.UUID;
import javax.crypto.SecretKey;
import org.springframework.http.HttpStatus;

public class JwtService {
  private final FairylandProperties properties;
  private final SecretKey key;

  public JwtService(FairylandProperties properties) {
    this.properties = properties;
    byte[] secret = properties.getJwt().getSecret().getBytes(StandardCharsets.UTF_8);
    if (secret.length < 32) {
      throw new IllegalStateException("JWT_SECRET must be at least 32 bytes");
    }
    this.key = Keys.hmacShaKeyFor(secret);
  }

  public String generateAccessToken(UUID userId, Role role, String email, String fullName) {
    return generateAccessToken(userId, role, email, fullName, null);
  }

  public String generateAccessToken(UUID userId, Role role, String email, String fullName, StudentType studentType) {
    Instant now = Instant.now();
    Instant exp = now.plus(properties.getJwt().getAccessMinutes(), ChronoUnit.MINUTES);
    var builder = Jwts.builder()
        .subject(userId.toString())
        .claim("role", role.name())
        .claim("email", email)
        .claim("name", fullName)
        .issuedAt(Date.from(now))
        .expiration(Date.from(exp));
    if (studentType != null) {
      builder.claim("studentType", studentType.name());
    }
    return builder.signWith(key).compact();
  }

  public AuthenticatedUser parse(String token) {
    try {
      Claims claims = Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
      return new AuthenticatedUser(
          UUID.fromString(claims.getSubject()),
          Role.valueOf(claims.get("role", String.class)),
          claims.get("email", String.class),
          claims.get("name", String.class),
          studentType(claims.get("studentType", String.class)));
    } catch (RuntimeException ex) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Session expired");
    }
  }

  private static StudentType studentType(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    try {
      return StudentType.valueOf(raw);
    } catch (IllegalArgumentException ex) {
      return null;
    }
  }
}
