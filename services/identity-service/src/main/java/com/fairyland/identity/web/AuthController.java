package com.fairyland.identity.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.identity.dto.IdentityDtos.AuthResponse;
import com.fairyland.identity.dto.IdentityDtos.LoginRequest;
import com.fairyland.identity.dto.IdentityDtos.RefreshRequest;
import com.fairyland.identity.dto.IdentityDtos.StudentLoginRequest;
import com.fairyland.identity.dto.IdentityDtos.StudentRegisterRequest;
import com.fairyland.identity.dto.IdentityDtos.StudentRegisterResponse;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordOtpRequest;
import com.fairyland.identity.dto.IdentityDtos.ResetPasswordRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpRequest;
import com.fairyland.identity.dto.IdentityDtos.SendOtpResponse;
import com.fairyland.identity.dto.IdentityDtos.VerifyOtpRequest;
import com.fairyland.identity.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/auth")
public class AuthController {
  private final AuthService authService;

  @Autowired
  public AuthController(AuthService authService) {
    this.authService = authService;
  }

  @PostMapping("/login")
  public AuthResponse login(@Valid @RequestBody LoginRequest request) {
    return authService.login(request);
  }

  @PostMapping("/student/register")
  @ResponseStatus(HttpStatus.CREATED)
  public StudentRegisterResponse registerStudent(@Valid @RequestBody StudentRegisterRequest request) {
    return authService.registerStudent(request);
  }

  @PostMapping("/student/login")
  public AuthResponse loginStudent(@Valid @RequestBody StudentLoginRequest request) {
    return authService.loginStudent(request);
  }

  @PostMapping({"/send-otp", "/otp/send"})
  public SendOtpResponse sendOtp(@Valid @RequestBody SendOtpRequest request) {
    return authService.sendOtp(request);
  }

  @PostMapping({"/verify-otp", "/otp/verify"})
  public AuthResponse verifyOtp(@Valid @RequestBody VerifyOtpRequest request) {
    return authService.verifyOtp(request);
  }

  @PostMapping("/check-otp")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void checkOtp(@Valid @RequestBody VerifyOtpRequest request) {
    authService.checkOtp(request);
  }

  @PostMapping("/refresh")
  public AuthResponse refresh(@Valid @RequestBody RefreshRequest request) {
    return authService.refresh(request.refreshToken());
  }

  @PostMapping("/logout")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void logout(@Valid @RequestBody RefreshRequest request) {
    authService.logout(request.refreshToken());
  }

  @PostMapping("/reset-password")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
    authService.resetPassword(request);
  }

  @PostMapping("/reset-password-otp")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void resetPasswordWithOtp(@Valid @RequestBody ResetPasswordOtpRequest request) {
    authService.resetPasswordWithOtp(request);
  }
}
