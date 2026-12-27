package com.fairyland.identity.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.events.DomainEvents.UserCreatedEvent;
import com.fairyland.common.ids.PublicIdGenerator;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.JwtService;
import com.fairyland.identity.domain.LoginOtp;
import com.fairyland.identity.domain.RefreshToken;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.dto.IdentityDtos.AuthResponse;
import com.fairyland.identity.dto.IdentityDtos.LoginRequest;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordOtpRequest;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpResponse;
import com.fairyland.identity.dto.IdentityDtos.StudentLoginRequest;
import com.fairyland.identity.dto.IdentityDtos.StudentRegisterRequest;
import com.fairyland.identity.dto.IdentityDtos.StudentRegisterResponse;
import com.fairyland.identity.dto.IdentityDtos.VerifyOtpRequest;
import com.fairyland.identity.repo.LoginOtpRepository;
import com.fairyland.identity.repo.RefreshTokenRepository;
import com.fairyland.identity.repo.UserRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {
  private static final int OTP_TTL_SECONDS = 300;
  private static final int OTP_RESEND_SECONDS = 60;
  private static final SecureRandom RANDOM = new SecureRandom();

  private final UserRepository users;
  private final RefreshTokenRepository refreshTokens;
  private final LoginOtpRepository otps;
  private final PasswordEncoder passwordEncoder;
  private final JwtService jwtService;
  private final FairylandProperties properties;
  private final UserService userService;
  private final OtpDeliveryService otpDelivery;
  private final EventPublisher events;

  @PersistenceContext
  private EntityManager entityManager;

  @Autowired
  public AuthService(
      UserRepository users,
      RefreshTokenRepository refreshTokens,
      LoginOtpRepository otps,
      PasswordEncoder passwordEncoder,
      JwtService jwtService,
      FairylandProperties properties,
      UserService userService,
      OtpDeliveryService otpDelivery,
      EventPublisher events) {
    this.users = users;
    this.refreshTokens = refreshTokens;
    this.otps = otps;
    this.passwordEncoder = passwordEncoder;
    this.jwtService = jwtService;
    this.properties = properties;
    this.userService = userService;
    this.otpDelivery = otpDelivery;
    this.events = events;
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
  public StudentRegisterResponse registerStudent(StudentRegisterRequest request) {
    String fullName = request.fullName() == null ? "" : request.fullName().trim();
    if (fullName.length() < 2 || fullName.length() > 160) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter your full name");
    }
    String mobile = normalizeMobile(request.mobile());
    String password = request.password() == null ? "" : request.password();
    if (password.length() < 8 || password.length() > 80) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a password of 8 to 80 characters");
    }
    if (mobileTaken(mobile)) {
      throw new ApiException(HttpStatus.CONFLICT, "This mobile number is already registered");
    }
    String email = mobile + "@student.fairyland.local";
    if (users.existsByEmail(email)) {
      throw new ApiException(HttpStatus.CONFLICT, "This mobile number is already registered");
    }
    UserAccount user = new UserAccount();
    user.setEmail(email);
    user.setFullName(fullName);
    user.setPhone(mobile);
    user.setRole(Role.STUDENT);
    user.setStudentType(StudentType.COACHING);
    user.setPasswordHash(passwordEncoder.encode(password));
    user.setActive(true);
    String studentCode = PublicIdGenerator.next(entityManager, "student_code_seq", "STU-");
    user.setPublicId(studentCode);
    users.saveAndFlush(user);
    insertStudentRecord(user, studentCode, mobile);
    events.publish("user.created", new UserCreatedEvent(user.getId(), user.getEmail(), user.getFullName(), user.getRole().name()));
    return new StudentRegisterResponse("Student account created. Sign in with your mobile number, email ID, and password.", mobile);
  }

  @Transactional
  public AuthResponse loginStudent(StudentLoginRequest request) {
    String loginId = request.loginId();
    if (loginId.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter your mobile number or email ID");
    }
    UserAccount user = findStudentLogin(loginId)
        .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Mobile number, email ID, or password is incorrect"));
    if (user.getRole() != Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This login is for students. Admin and Teacher accounts use staff login.");
    }
    if (user.getStudentType() == StudentType.SCHOOL) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is for school. Open the school app to sign in.");
    }
    if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
      throw new ApiException(HttpStatus.UNAUTHORIZED, "Mobile number, email ID, or password is incorrect");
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
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number, email ID, or username");
    }
    UserAccount user = findRegistered(identifier)
        .orElseThrow(() -> new ApiException(
            HttpStatus.NOT_FOUND,
            "This phone, email, or username is not registered. Ask your institute to create your account."));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    String channel = resolveChannel(request.channel(), identifier);
    String destination = destinationFor(user, channel);
    otps.findFirstByDestinationAndVerifiedFalseOrderByCreatedAtDesc(destination).ifPresent(existing -> {
      if (existing.getCreatedAt().isAfter(Instant.now().minusSeconds(OTP_RESEND_SECONDS))) {
        throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "Please wait before requesting another OTP");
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
    OtpDeliveryService.DeliveryResult delivery = otpDelivery.send(channel, destination, otp);
    if (!delivery.delivered() && !otpDelivery.echoOtp()) {
      throw new ApiException(
          HttpStatus.SERVICE_UNAVAILABLE,
          delivery.reason() == null ? "Could not send the OTP. Try again." : delivery.reason());
    }
    return new SendOtpResponse(
        channel,
        mask(channel, destination),
        OTP_TTL_SECONDS,
        OTP_RESEND_SECONDS,
        otpDelivery.echoOtp() ? otp : null,
        delivery.delivered());
  }

  @Transactional
  public AuthResponse verifyOtp(VerifyOtpRequest request) {
    UserAccount user = consumeOtp(request.identifier(), request.channel(), request.otp());
    user = userService.ensurePublicId(user);
    return issue(user);
  }

  @Transactional
  public void checkOtp(VerifyOtpRequest request) {
    matchOtp(request.identifier(), request.channel(), request.otp(), false);
  }

  @Transactional
  public void resetPasswordWithOtp(ResetPasswordOtpRequest request) {
    String password = request.newPassword() == null ? "" : request.newPassword();
    if (password.length() < 8 || password.length() > 80) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a password of 8 to 80 characters");
    }
    UserAccount user = consumeOtp(request.identifier(), request.channel(), request.otp());
    user.setPasswordHash(passwordEncoder.encode(password));
    users.save(user);
    refreshTokens.deleteByUserId(user.getId());
  }

  private UserAccount consumeOtp(String rawIdentifier, String rawChannel, String rawOtp) {
    return matchOtp(rawIdentifier, rawChannel, rawOtp, true);
  }

  private UserAccount matchOtp(String rawIdentifier, String rawChannel, String rawOtp, boolean consume) {
    String identifier = rawIdentifier == null ? "" : rawIdentifier.trim();
    String otp = rawOtp == null ? "" : rawOtp.trim();
    if (identifier.isBlank() || otp.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the phone, email, or username and the OTP");
    }
    UserAccount user = findRegistered(identifier)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "This phone, email, or username is not registered"));
    if (!user.isActive()) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This account is disabled");
    }
    String channel = resolveChannel(rawChannel, identifier);
    String destination = destinationFor(user, channel);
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
    if (consume) {
      row.setVerified(true);
      row.setVerifiedAt(Instant.now());
      otps.save(row);
    }
    return user;
  }

  private String resolveChannel(String rawChannel, String identifier) {
    if (rawChannel != null && !rawChannel.isBlank()) {
      String channel = rawChannel.trim().toUpperCase();
      if (!"PHONE".equals(channel) && !"EMAIL".equals(channel)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Choose phone number or email ID");
      }
      return channel;
    }
    return identifier.contains("@") ? "EMAIL" : "PHONE";
  }

  private String destinationFor(UserAccount user, String channel) {
    if ("EMAIL".equals(channel)) {
      if (user.getEmail() == null || user.getEmail().isBlank()) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "This account has no registered email ID");
      }
      return normalize(user.getEmail());
    }
    String phone = digits(user.getPhone());
    if (phone.length() < 10) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This account has no registered mobile number. Use Email ID.");
    }
    return phone;
  }

  private String normalizeMobile(String raw) {
    String mobile = digits(raw);
    if (mobile.length() == 12 && mobile.startsWith("91")) {
      mobile = mobile.substring(2);
    }
    if (!mobile.matches("[6-9]\\d{9}")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid 10-digit mobile number");
    }
    return mobile;
  }

  private boolean mobileTaken(String mobile) {
    if (users.existsByPhone(mobile) || findByMobile(mobile).isPresent()) {
      return true;
    }
    Number count = (Number) entityManager
        .createNativeQuery(
            "select count(*) from students where regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g') = :mobile")
        .setParameter("mobile", mobile)
        .getSingleResult();
    return count.longValue() > 0;
  }

  private java.util.Optional<UserAccount> findStudentLogin(String loginId) {
    if (loginId.contains("@")) {
      String email = normalize(loginId);
      if (!email.matches("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid email ID");
      }
      return users.findByEmail(email);
    }
    return findByMobile(normalizeMobile(loginId));
  }

  private java.util.Optional<UserAccount> findByMobile(String mobile) {
    List<UserAccount> exact = users.findAllByPhone(mobile);
    if (!exact.isEmpty()) {
      return exact.stream().filter(user -> user.getRole() == Role.STUDENT).findFirst()
          .or(() -> java.util.Optional.of(exact.get(0)));
    }
    return users.findByPhoneIsNotNull().stream()
        .filter(user -> mobile.equals(digits(user.getPhone()))
            || mobile.equals(normalizeStoredMobile(user.getPhone())))
        .sorted((left, right) -> Boolean.compare(right.getRole() == Role.STUDENT, left.getRole() == Role.STUDENT))
        .findFirst();
  }

  private static String normalizeStoredMobile(String raw) {
    String mobile = digits(raw);
    if (mobile.length() == 12 && mobile.startsWith("91")) {
      return mobile.substring(2);
    }
    return mobile;
  }

  private void insertStudentRecord(UserAccount user, String studentCode, String mobile) {
    String username = uniqueUsername(mobile);
    entityManager
        .createNativeQuery(
            """
            insert into students (
              id, student_code, user_id, username, full_name, date_of_birth, email, phone, account_status, created_at
            ) values (
              :id, :studentCode, :userId, :username, :fullName, :dateOfBirth, :email, :phone, 'ACTIVE', now()
            )
            """)
        .setParameter("id", UUID.randomUUID())
        .setParameter("studentCode", studentCode)
        .setParameter("userId", user.getId())
        .setParameter("username", username)
        .setParameter("fullName", user.getFullName())
        .setParameter("dateOfBirth", LocalDate.of(2000, 1, 1))
        .setParameter("email", user.getEmail())
        .setParameter("phone", mobile)
        .executeUpdate();
  }

  private String uniqueUsername(String mobile) {
    if (!usernameTaken(mobile)) {
      return mobile;
    }
    String fallback = "s" + mobile;
    if (!usernameTaken(fallback)) {
      return fallback;
    }
    return "s" + mobile + UUID.randomUUID().toString().substring(0, 4);
  }

  private boolean usernameTaken(String username) {
    Number count = (Number) entityManager
        .createNativeQuery("select count(*) from students where username = :username")
        .setParameter("username", username)
        .getSingleResult();
    return count.longValue() > 0;
  }

  private java.util.Optional<UserAccount> findRegistered(String identifier) {
    if (identifier.contains("@")) {
      return users.findByEmail(normalize(identifier));
    }
    String phone = digits(identifier);
    if (phone.length() >= 10) {
      return users.findByPhone(identifier.trim())
          .or(() -> users.findByPhone(phone))
          .or(() -> users.findByPhoneIsNotNull().stream()
              .filter(user -> phone.equals(digits(user.getPhone())))
              .findFirst());
    }
    return users.findByPublicIdIgnoreCase(identifier.trim())
        .or(() -> users.findByEmail(normalize(identifier)));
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
