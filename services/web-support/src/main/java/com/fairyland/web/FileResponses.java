package com.fairyland.web;

import jakarta.servlet.http.HttpServletRequest;
import java.io.InputStream;
import java.util.List;
import java.util.function.BiFunction;
import java.util.function.Supplier;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpRange;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

public final class FileResponses {
  private FileResponses() {}

  public static ResponseEntity<StreamingResponseBody> attachment(String filename, String contentType, long size, InputStream stream) {
    MediaType mediaType = mediaType(contentType);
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
    MediaType mediaType = mediaType(contentType);
    StreamingResponseBody body = output -> {
      try (stream) {
        stream.transferTo(output);
      }
    };
    return ResponseEntity.ok().contentType(mediaType).body(body);
  }

  /**
   * Streams media with HTTP Range support (required for browser video players).
   */
  public static ResponseEntity<StreamingResponseBody> streamMedia(
      HttpServletRequest request,
      String contentType,
      long size,
      Supplier<InputStream> fullStream,
      BiFunction<Long, Long, InputStream> rangedStream) {
    if (size <= 0) {
      return inline(contentType, fullStream.get());
    }
    MediaType mediaType = mediaType(contentType);
    String rangeHeader = request.getHeader(HttpHeaders.RANGE);
    if (rangeHeader == null || rangeHeader.isBlank()) {
      StreamingResponseBody body = output -> {
        try (InputStream stream = fullStream.get()) {
          stream.transferTo(output);
        }
      };
      return ResponseEntity.ok()
          .contentType(mediaType)
          .header(HttpHeaders.ACCEPT_RANGES, "bytes")
          .contentLength(size)
          .body(body);
    }
    List<HttpRange> ranges = HttpRange.parseRanges(rangeHeader);
    if (ranges.isEmpty()) {
      return ResponseEntity.status(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
          .header(HttpHeaders.CONTENT_RANGE, "bytes */" + size)
          .build();
    }
    HttpRange range = ranges.get(0);
    long start = range.getRangeStart(size);
    long end = range.getRangeEnd(size);
    long contentLength = end - start + 1;
    StreamingResponseBody body = output -> {
      try (InputStream stream = rangedStream.apply(start, end)) {
        stream.transferTo(output);
      }
    };
    return ResponseEntity.status(HttpStatus.PARTIAL_CONTENT)
        .contentType(mediaType)
        .header(HttpHeaders.ACCEPT_RANGES, "bytes")
        .header(HttpHeaders.CONTENT_RANGE, "bytes " + start + "-" + end + "/" + size)
        .contentLength(contentLength)
        .body(body);
  }

  private static MediaType mediaType(String contentType) {
    try {
      return MediaType.parseMediaType(contentType == null || contentType.isBlank() ? "application/octet-stream" : contentType);
    } catch (RuntimeException ex) {
      return MediaType.APPLICATION_OCTET_STREAM;
    }
  }
}
