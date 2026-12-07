package com.fairyland.identity.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.JwtService;
import com.fairyland.identity.domain.RefreshToken;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.dto.IdentityDtos.AuthResponse;
import com.fairyland.identity.dto.IdentityDtos.LoginRequest;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordRequest;
import com.fairyland.identity.repo.RefreshTokenRepository;
import com.fairyland.identity.repo.UserRepository;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {
  private final UserRepository users;
  private final RefreshTokenRepository refreshTokens;
  private final PasswordEncoder passwordEncoder;
  private final JwtService jwtService;
  private final FairylandProperties properties;
  private final UserService userService;

  @Autowired
  public AuthService(
      UserRepository users,
      RefreshTokenRepository refreshTokens,
      PasswordEncoder passwordEncoder,
      JwtService jwtService,
      FairylandProperties properties,
      UserService userService) {
    this.users = users;
    this.refreshTokens = refreshTokens;
    this.passwordEncoder = passwordEncoder;
    this.jwtService = jwtService;
    this.properties = properties;
    this.userService = userService;
  }

  @Transactional
  public AuthResponse login(LoginRequest request) {
    UserAccount user = users.findByEmail(normalize(request.email()))
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Email or password is incorrect"));
    if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Email or password is incorrect");
    }
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    user = userService.ensurePublicId(user);
    return issue(user);
  }

  @Transactional
  public AuthResponse refresh(String rawToken) {
    RefreshToken stored = refreshTokens.findByTokenHash(TokenHasher.sha256(rawToken))
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Session expired"));
    refreshTokens.delete(stored);
    if (stored.getExpiresAt().isBefore(Instant.now())) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Session expired");
    }
    UserAccount user = users.findById(stored.getUserId())
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Session expired"));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    user = userService.ensurePublicId(user);
    return issue(user);
  }

  @Transactional
  public void logout(String rawToken) {
    refreshTokens.deleteByTokenHash(TokenHasher.sha256(rawToken));
  }

  @Transactional
  public void resetPassword(ResetPasswordRequest request) {
    String password = request.newPassword() == null ? "" : request.newPassword();
    if (password.length() < 8 || password.length() > 80) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a password of 8 to 80 characters");
    }
    UserAccount user = users.findByEmail(normalize(request.email()))
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "No account uses that email"));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    user.setPasswordHash(passwordEncoder.encode(password));
    users.save(user);
    refreshTokens.deleteByUserId(user.getId());
  }

  private AuthResponse issue(UserAccount user) {
    String raw = TokenHasher.newRefreshToken();
    RefreshToken token = new RefreshToken();
    token.setUserId(user.getId());
    token.setTokenHash(TokenHasher.sha256(raw));
    token.setExpiresAt(Instant.now().plus(properties.getJwt().getRefreshDays(), ChronoUnit.DAYS));
    refreshTokens.save(token);
    String access = jwtService.generateAccessToken(
        user.getId(), user.getRole(), user.getEmail(), user.getFullName(), user.getStudentType());
    return new AuthResponse(
        access,
        raw,
        user.getId(),
        user.getPublicId(),
        user.getFullName(),
        user.getEmail(),
        user.getRole(),
        user.getStudentType());
  }

  public static String normalize(String email) {
    return email.trim().toLowerCase();
  }
}
