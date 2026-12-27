package com.fairyland.identity.dto;

import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;

public final class IdentityDtos {
  private IdentityDtos() {}

  public record LoginRequest(String email, String identifier, @NotBlank String password) {
    public String loginId() {
      if (identifier != null && !identifier.isBlank()) {
        return identifier.trim();
      }
      return email == null ? "" : email.trim();
    }
  }

  public record StudentRegisterRequest(
      @NotBlank String fullName,
      @NotBlank String mobile,
      @NotBlank @Size(min = 8, max = 80) String password) {}

  public record StudentLoginRequest(
      String mobile,
      String email,
      String identifier,
      @NotBlank String password) {
    public String loginId() {
      if (identifier != null && !identifier.isBlank()) {
        return identifier.trim();
      }
      if (email != null && !email.isBlank()) {
        return email.trim();
      }
      return mobile == null ? "" : mobile.trim();
    }
  }

  public record StudentRegisterResponse(String message, String mobile) {}

  public record SendOtpRequest(@NotBlank String identifier, String channel) {}

  public record VerifyOtpRequest(@NotBlank String identifier, @NotBlank String otp, String channel) {}

  public record SendOtpResponse(
      String channel,
      String destination,
      int expiresInSeconds,
      int resendAfterSeconds,
      String devOtp,
      boolean delivered) {}

  public record ResetPasswordRequest(
      @Email @NotBlank String email,
      @NotBlank @Size(min = 8, max = 80) String newPassword) {}

  public record ResetPasswordOtpRequest(
      @NotBlank String identifier,
      String channel,
      @NotBlank String otp,
      @NotBlank @Size(min = 8, max = 80) String newPassword) {}

  public record RefreshRequest(@NotBlank String refreshToken) {}

  public record AuthResponse(
      String accessToken,
      String refreshToken,
      UUID userId,
      String publicId,
      String fullName,
      String email,
      Role role,
      StudentType studentType) {}

  public record CreateUserRequest(
      @NotBlank String fullName,
      @Email @NotBlank String email,
      @NotBlank @Size(min = 8, max = 80) String password,
      @NotNull Role role,
      String phone,
      StudentType studentType) {}

  public record UpdateUserRequest(Boolean active) {}

  public record UserResponse(
      UUID id,
      String publicId,
      String fullName,
      String email,
      String phone,
      Role role,
      StudentType studentType,
      boolean active,
      Instant createdAt) {}
}
