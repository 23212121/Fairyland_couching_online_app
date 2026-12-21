package com.fairyland.academic.service;

import com.fairyland.academic.domain.ContentLibraryItem;
import com.fairyland.academic.domain.VideoUploadSession;
import com.fairyland.academic.dto.LmsDtos.ContentLibraryItemView;
import com.fairyland.academic.dto.LmsDtos.ContentPlayUrlResponse;
import com.fairyland.academic.dto.LmsDtos.UpdateContentLibraryRequest;
import com.fairyland.academic.repo.ContentLibraryRepository;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StoredObject;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ContentLibraryService {
  private final ContentLibraryRepository items;
  private final ObjectStorage storage;

  public ContentLibraryService(ContentLibraryRepository items, ObjectStorage storage) {
    this.items = items;
    this.storage = storage;
  }

  @Transactional
  public ContentLibraryItemView registerFromUpload(
      AuthenticatedUser user, VideoUploadSession session, StoredObject stored) {
    AccessGuard.requireTeacherOrAdmin(user);
    ContentLibraryItem row = new ContentLibraryItem();
    row.setTitle(session.getTitle());
    row.setDescription(session.getDescription());
    row.setContentType("VIDEO");
    row.setCatalogSubjectId(session.getCatalogSubjectId());
    row.setObjectKey(stored.objectKey());
    row.setBucket(stored.bucket());
    row.setS3Location(stored.s3Location());
    row.setFileName(session.getFileName());
    row.setContentMime(session.getContentType());
    row.setSizeBytes(session.getFileSize());
    row.setStatus("DRAFT");
    row.setUploadedBy(user.id());
    items.save(row);
    return toView(row);
  }

  @Transactional(readOnly = true)
  public List<ContentLibraryItemView> list(String statusFilter) {
    List<ContentLibraryItem> rows;
    if (statusFilter == null || statusFilter.isBlank()) {
      rows = items.findAll();
      rows.sort((a, b) -> b.getCreatedAt().compareTo(a.getCreatedAt()));
    } else {
      rows = items.findByStatusOrderByCreatedAtDesc(statusFilter.trim().toUpperCase(Locale.ROOT));
    }
    List<ContentLibraryItemView> out = new ArrayList<>();
    for (ContentLibraryItem row : rows) {
      out.add(toView(row));
    }
    return out;
  }

  @Transactional
  public ContentLibraryItemView update(AuthenticatedUser user, UUID id, UpdateContentLibraryRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    ContentLibraryItem row = require(id);
    if (body.title() != null && !body.title().isBlank()) {
      String title = body.title().trim();
      row.setTitle(title.length() > 255 ? title.substring(0, 255) : title);
    }
    if (body.description() != null) {
      row.setDescription(clean(body.description(), 4000));
    }
    if (body.catalogSubjectId() != null) {
      row.setCatalogSubjectId(body.catalogSubjectId());
    }
    if (body.topicLabel() != null) {
      row.setTopicLabel(clean(body.topicLabel(), 200));
    }
    if (body.status() != null && !body.status().isBlank()) {
      String status = body.status().trim().toUpperCase(Locale.ROOT);
      if (!status.equals("DRAFT") && !status.equals("APPROVED") && !status.equals("ARCHIVED")) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid library status");
      }
      row.setStatus(status);
      if ("APPROVED".equals(status)) {
        row.setApprovedBy(user.id());
        row.setApprovedAt(Instant.now());
      }
    }
    items.save(row);
    return toView(row);
  }

  @Transactional(readOnly = true)
  public ContentPlayUrlResponse playUrl(AuthenticatedUser user, UUID id) {
    AccessGuard.requireCoachingAccess(user);
    ContentLibraryItem row = require(id);
    String url = storage
        .presignedGetUrl(row.getObjectKey(), Duration.ofMinutes(90))
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_GATEWAY, "Could not sign play URL"));
    return new ContentPlayUrlResponse(id, url);
  }

  public ContentLibraryItem require(UUID id) {
    return items.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Library item not found"));
  }

  public ContentLibraryItemView toView(ContentLibraryItem row) {
    return new ContentLibraryItemView(
        row.getId(),
        row.getTitle(),
        row.getDescription(),
        row.getContentType(),
        row.getCatalogSubjectId(),
        row.getTopicLabel(),
        row.getFileName(),
        row.getContentMime(),
        row.getSizeBytes(),
        row.getDurationSeconds(),
        row.getStatus(),
        row.getUploadedBy(),
        row.getCreatedAt(),
        row.getUpdatedAt());
  }

  private static String clean(String raw, int max) {
    if (raw == null) return null;
    String value = raw.trim();
    if (value.isBlank()) return null;
    return value.length() > max ? value.substring(0, max) : value;
  }
}