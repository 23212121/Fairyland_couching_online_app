package com.fairyland.academic.web;

import com.fairyland.academic.dto.VideoUploadDtos.AbortRequest;
import com.fairyland.academic.dto.VideoUploadDtos.CompleteRequest;
import com.fairyland.academic.dto.VideoUploadDtos.CompleteResponse;
import com.fairyland.academic.dto.VideoUploadDtos.InitiateRequest;
import com.fairyland.academic.dto.VideoUploadDtos.InitiateResponse;
import com.fairyland.academic.dto.VideoUploadDtos.PartUrlsRequest;
import com.fairyland.academic.dto.VideoUploadDtos.PartUrlsResponse;
import com.fairyland.academic.dto.VideoUploadDtos.ResumeRequest;
import com.fairyland.academic.dto.VideoUploadDtos.UploadStatusResponse;
import com.fairyland.academic.service.VideoMultipartUploadService;
import com.fairyland.common.api.ApiException;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.util.UUID;
import jakarta.servlet.ServletInputStream;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class VideoUploadController {
  private final VideoMultipartUploadService uploads;

  public VideoUploadController(VideoMultipartUploadService uploads) {
    this.uploads = uploads;
  }

  @PostMapping("/api/videos/upload/initiate")
  public InitiateResponse initiate(@Valid @RequestBody InitiateRequest body, HttpServletRequest request) {
    return uploads.initiate(CurrentUsers.require(request), body);
  }

  @PostMapping("/api/videos/upload/part-urls")
  public PartUrlsResponse partUrls(@Valid @RequestBody PartUrlsRequest body, HttpServletRequest request) {
    return uploads.partUrls(CurrentUsers.require(request), body);
  }

  @PostMapping("/api/videos/upload/complete")
  public CompleteResponse complete(@Valid @RequestBody CompleteRequest body, HttpServletRequest request) {
    return uploads.complete(CurrentUsers.require(request), body);
  }

  @GetMapping("/api/videos/upload/{sessionId}/status")
  public UploadStatusResponse status(@PathVariable UUID sessionId, HttpServletRequest request) {
    return uploads.status(CurrentUsers.require(request), sessionId);
  }

  @PostMapping("/api/videos/upload/resume")
  public PartUrlsResponse resume(@Valid @RequestBody ResumeRequest body, HttpServletRequest request) {
    return uploads.resume(CurrentUsers.require(request), body);
  }

  @PostMapping("/api/videos/upload/abort")
  public void abort(@Valid @RequestBody AbortRequest body, HttpServletRequest request) {
    uploads.abort(CurrentUsers.require(request), body);
  }

  /** Proxies one multipart chunk to storage (used by Flutter web when direct S3 PUT is unavailable). */
  @PutMapping("/api/videos/upload/{sessionId}/parts/{partNumber}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void uploadPart(
      @PathVariable UUID sessionId,
      @PathVariable int partNumber,
      HttpServletRequest request) throws Exception {
    long length = request.getContentLengthLong();
    if (length <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Content-Length is required for each chunk");
    }
    try (ServletInputStream body = request.getInputStream()) {
      uploads.uploadPart(CurrentUsers.require(request), sessionId, partNumber, body, length);
    }
  }
}