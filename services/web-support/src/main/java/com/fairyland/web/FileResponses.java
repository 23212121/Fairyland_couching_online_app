package com.fairyland.web;

import java.io.InputStream;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

public final class FileResponses {
  private FileResponses() {}

  public static ResponseEntity<StreamingResponseBody> attachment(String filename, String contentType, long size, InputStream stream) {
    MediaType mediaType;
    try {
      mediaType = MediaType.parseMediaType(contentType == null || contentType.isBlank() ? "application/octet-stream" : contentType);
    } catch (RuntimeException ex) {
      mediaType = MediaType.APPLICATION_OCTET_STREAM;
    }
    StreamingResponseBody body = output -> {
      try (stream) {
        stream.transferTo(output);
      }
    };
    return ResponseEntity.ok()
        .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + filename.replace("\"", "") + "\"")
        .contentType(mediaType)
        .contentLength(size)
        .body(body);
  }

  public static ResponseEntity<StreamingResponseBody> inline(String contentType, InputStream stream) {
    MediaType mediaType;
    try {
      mediaType = MediaType.parseMediaType(contentType == null || contentType.isBlank() ? "application/octet-stream" : contentType);
    } catch (RuntimeException ex) {
      mediaType = MediaType.APPLICATION_OCTET_STREAM;
    }
    StreamingResponseBody body = output -> {
      try (stream) {
        stream.transferTo(output);
      }
    };
    return ResponseEntity.ok().contentType(mediaType).body(body);
  }
}
