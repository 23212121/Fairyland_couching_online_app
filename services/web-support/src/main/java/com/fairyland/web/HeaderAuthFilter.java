package com.fairyland.web;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.security.AuthHeaders;
import com.fairyland.common.security.JwtService;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.springframework.http.HttpHeaders;
import org.springframework.web.filter.OncePerRequestFilter;

public class HeaderAuthFilter extends OncePerRequestFilter {
  private final JwtService jwtService;
  private final FairylandProperties properties;

  public HeaderAuthFilter(JwtService jwtService, FairylandProperties properties) {
    this.jwtService = jwtService;
    this.properties = properties;
  }

  @Override
  protected boolean shouldNotFilter(HttpServletRequest request) {
    if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
      return true;
    }
    String path = request.getRequestURI();
    return "/health".equals(path)
        || "/api/auth/login".equals(path)
        || "/api/auth/student/login".equals(path)
        || "/api/auth/student/register".equals(path)
        || "/api/auth/refresh".equals(path)
        || "/api/auth/logout".equals(path)
        || "/api/auth/reset-password".equals(path)
        || "/api/auth/reset-password-otp".equals(path)
        || "/api/auth/send-otp".equals(path)
        || "/api/auth/verify-otp".equals(path)
        || "/api/auth/check-otp".equals(path)
        || "/api/auth/otp/send".equals(path)
        || "/api/auth/otp/verify".equals(path)
        || "/api/payments/webhook/razorpay".equals(path)
        || "/api/coaching/payments/webhook".equals(path);
  }

  @Override
  protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
      throws ServletException, IOException {
    String path = request.getRequestURI();
    if (path.startsWith("/internal/")) {
      String token = request.getHeader(AuthHeaders.INTERNAL);
      if (token == null || !token.equals(properties.getInternalToken())) {
        write(response, 401, "Internal request was rejected");
        return;
      }
      filterChain.doFilter(request, response);
      return;
    }
    String header = request.getHeader(HttpHeaders.AUTHORIZATION);
    if (header == null || !header.startsWith("Bearer ")) {
      write(response, 401, "Sign in required");
      return;
    }
    try {
      request.setAttribute(AuthHeaders.USER_ATTR, jwtService.parse(header.substring(7)));
      filterChain.doFilter(request, response);
    } catch (RuntimeException ex) {
      write(response, 401, "Session expired");
    }
  }

  private void write(HttpServletResponse response, int status, String message) throws IOException {
    response.setStatus(status);
    response.setContentType("application/json");
    response.setCharacterEncoding(StandardCharsets.UTF_8.name());
    response.getWriter().write("{\"message\":\"" + message + "\"}");
  }
}
