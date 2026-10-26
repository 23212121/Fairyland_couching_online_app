package com.fairyland.academic.util;

import jakarta.servlet.http.HttpServletRequest;

public final class ClientIpUtils {
  private ClientIpUtils() {}

  public static String resolve(HttpServletRequest request) {
    if (request == null) {
      return "";
    }
    String forwarded = request.getHeader("X-Forwarded-For");
    if (forwarded != null && !forwarded.isBlank()) {
      int comma = forwarded.indexOf(',');
      return (comma > 0 ? forwarded.substring(0, comma) : forwarded).trim();
    }
    String realIp = request.getHeader("X-Real-IP");
    if (realIp != null && !realIp.isBlank()) {
      return realIp.trim();
    }
    return request.getRemoteAddr() == null ? "" : request.getRemoteAddr().trim();
  }
}
