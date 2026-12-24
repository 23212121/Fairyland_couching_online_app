package com.fairyland.identity.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.JwtService;
import com.fairyland.identity.domain.LoginOtp;
import com.fairyland.identity.domain.RefreshToken;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.dto.IdentityDtos.AuthResponse;
import com.fairyland.identity.dto.IdentityDtos.LoginRequest;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpResponse;
import com.fairyland.identity.dto.IdentityDtos.VerifyOtpRequest;
import com.fairyland.identity.repo.LoginOtpRepository;
import com.fairyland.identity.repo.RefreshTokenRepository;
import com.fairyland.identity.repo.UserRepository;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {
  private static final int OTP_TTL_SECONDS = 300;
  private static final SecureRandom RANDOM = new SecureRandom();

  private final UserRepository users;
  private final RefreshTokenRepository refreshTokens;
  private final LoginOtpRepository otps;
  private final PasswordEncoder passwordEncoder;
  private final JwtService jwtService;
  private final FairylandProperties properties;
  private final UserService userService;
  private final OtpDeliveryService otpDelivery;

  @Autowired
  public AuthService(
      UserRepository users,
      RefreshTokenRepository refreshTokens,
      LoginOtpRepository otps,
      PasswordEncoder passwordEncoder,
      JwtService jwtService,
      FairylandProperties properties,
      UserService userService,
      OtpDeliveryService otpDelivery) {
    this.users = users;
    this.refreshTokens = refreshTokens;
    this.otps = otps;
    this.passwordEncoder = passwordEncoder;
    this.jwtService = jwtService;
    this.properties = properties;
    this.userService = userService;
    this.otpDelivery = otpDelivery;
  }

  @Transactional
  public AuthResponse login(LoginRequest request) {
    String loginId = request.loginId();
    if (loginId.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number or email ID");
    }
    UserAccount user = findRegistered(loginId)
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Phone, email, or password is incorrect"));
    if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Phone, email, or password is incorrect");
    }
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    user = userService.ensurePublicId(user);
    return issue(user);
  }

  @Transactional
  public SendOtpResponse sendOtp(SendOtpRequest request) {
    String identifier = request.identifier() == null ? "" : request.identifier().trim();
    if (identifier.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number or email ID");
    }
    boolean email = identifier.contains("@");
    if (email && !identifier.contains(".")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid email ID");
    }
    if (!email && digits(identifier).length() < 10) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid phone number");
    }
    UserAccount user = findRegistered(identifier)
        .orElseThrow(() -> new ApiException(
            HttpStatus.NOT_FOUND,
            "This phone or email is not registered. Ask your institute to create your account."));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    String channel = email ? "EMAIL" : "PHONE";
    String destination = email ? normalize(user.getEmail()) : digits(user.getPhone() == null ? identifier : user.getPhone());
    otps.findFirstByDestinationAndVerifiedFalseOrderByCreatedAtDesc(destination).ifPresent(existing -> {
      if (existing.getCreatedAt().isAfter(Instant.now().minusSeconds(30))) {
        throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "Please wait a few seconds before requesting another OTP");
      }
      existing.setVerified(true);
      existing.setVerifiedAt(Instant.now());
      otps.save(existing);
    });
    String otp = String.format("%06d", RANDOM.nextInt(1_000_000));
    LoginOtp row = new LoginOtp();
    row.setDestination(destination);
    row.setChannel(channel);
    row.setOtpHash(TokenHasher.sha256(otp));
    row.setExpiresAt(Instant.now().plusSeconds(OTP_TTL_SECONDS));
    row.setVerified(false);
    otps.save(row);
    otpDelivery.send(channel, destination, otp);
    return new SendOtpResponse(channel, mask(channel, destination), OTP_TTL_SECONDS, otpDelivery.echoOtp() ? otp : null);
  }

  @Transactional
  public AuthResponse verifyOtp(VerifyOtpRequest request) {
    String identifier = request.identifier() == null ? "" : request.identifier().trim();
    String otp = request.otp() == null ? "" : request.otp().trim();
    if (identifier.isBlank() || otp.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the phone or email and the OTP");
    }
    UserAccount user = findRegistered(identifier)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "This phone or email is not registered"));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    String destination = identifier.contains("@")
        ? normalize(user.getEmail())
        : digits(user.getPhone() == null ? identifier : user.getPhone());
    LoginOtp row = otps.findFirstByDestinationAndVerifiedFalseOrderByCreatedAtDesc(destination)
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "OTP is incorrect or expired. Request a new OTP."));
    if (row.getExpiresAt().isBefore(Instant.now())) {
      row.setVerified(true);
      row.setVerifiedAt(Instant.now());
      otps.save(row);
      throw new ApiException(HttpStatus.UNAUTHORIZED, "OTP has expired. Request a new OTP.");
    }
    if (!TokenHasher.sha256(otp).equals(row.getOtpHash())) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Incorrect OTP. Try again.");
    }
    row.setVerified(true);
    row.setVerifiedAt(Instant.now());
    otps.save(row);
    user = userService.ensurePublicId(user);
    return issue(user);
  }

  private java.util.Optional<UserAccount> findRegistered(String identifier) {
    if (identifier.contains("@")) {
      return users.findByEmail(normalize(identifier));
    }
    String phone = digits(identifier);
    return users.findByPhone(identifier.trim())
        .or(() -> users.findByPhone(phone))
        .or(() -> users.findByPhoneIsNotNull().stream()
            .filter(user -> phone.equals(digits(user.getPhone())))
            .findFirst());
  }

  private static String digits(String value) {
    if (value == null) {
      return "";
    }
    return value.replaceAll("\\D", "");
  }

  private static String mask(String channel, String destination) {
    if ("EMAIL".equals(channel)) {
      int at = destination.indexOf('@');
      if (at <= 1) {
        return destination;
      }
      return destination.charAt(0) + "***" + destination.substring(at);
    }
    if (destination.length() < 4) {
      return destination;
    }
    return "******" + destination.substring(destination.length() - 4);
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
