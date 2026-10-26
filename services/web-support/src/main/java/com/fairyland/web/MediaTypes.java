package com.fairyland.web;

import java.util.Locale;

public final class MediaTypes {
  private MediaTypes() {}

  public static String videoContentType(String fileName, String contentType) {
    if (contentType != null && !contentType.isBlank() && contentType.startsWith("video/")) {
      return contentType;
    }
    String lower = fileName == null ? "" : fileName.toLowerCase(Locale.ROOT);
    if (lower.endsWith(".mp4") || lower.endsWith(".m4v")) {
      return "video/mp4";
    }
    if (lower.endsWith(".webm")) {
      return "video/webm";
    }
    if (lower.endsWith(".mov")) {
      return "video/quicktime";
    }
    if (lower.endsWith(".mkv")) {
      return "video/x-matroska";
    }
    if (lower.endsWith(".avi")) {
      return "video/x-msvideo";
    }
    if (contentType != null && !contentType.isBlank()) {
      return contentType;
    }
    return "video/mp4";
  }
}
