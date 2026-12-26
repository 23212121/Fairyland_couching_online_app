package com.fairyland.academic.service;

import com.fairyland.academic.domain.AppMenu;
import com.fairyland.academic.domain.VideoUploadPart;
import com.fairyland.academic.domain.UploadTarget;
import com.fairyland.academic.domain.VideoUploadSession;
import com.fairyland.academic.domain.VideoUploadSessionStatus;
import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.LmsDtos.ContentLibraryItemView;
import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.VideoUploadDtos.AbortRequest;
import com.fairyland.academic.dto.VideoUploadDtos.CompleteRequest;
import com.fairyland.academic.dto.VideoUploadDtos.CompleteResponse;
import com.fairyland.academic.dto.VideoUploadDtos.InitiateRequest;
import com.fairyland.academic.dto.VideoUploadDtos.InitiateResponse;
import com.fairyland.academic.dto.VideoUploadDtos.PartUrlItem;
import com.fairyland.academic.dto.VideoUploadDtos.PartUrlsRequest;
import com.fairyland.academic.dto.VideoUploadDtos.PartUrlsResponse;
import com.fairyland.academic.dto.VideoUploadDtos.ResumeRequest;
import com.fairyland.academic.dto.VideoUploadDtos.UploadStatusResponse;
import com.fairyland.academic.repo.VideoUploadPartRepository;
import com.fairyland.academic.repo.VideoUploadSessionRepository;
import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.ObjectStorage.ListedPart;
import com.fairyland.common.storage.ObjectStorage.MultipartUploadRef;
import java.io.InputStream;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class VideoMultipartUploadService {
  private final VideoUploadSessionRepository sessions;
  private final VideoUploadPartRepository parts;
  private final MenuService menus;
  private final ContentLibraryService contentLibrary;
  private final CatalogService catalog;
  private final PortalVideoService portal;
  private final ObjectStorage storage;
  private final FairylandProperties properties;

  public VideoMultipartUploadService(
      VideoUploadSessionRepository sessions,
      VideoUploadPartRepository parts,
      MenuService menus,
      ContentLibraryService contentLibrary,
      CatalogService catalog,
      PortalVideoService portal,
      ObjectStorage storage,
      FairylandProperties properties) {
    this.sessions = sessions;
    this.parts = parts;
    this.menus = menus;
    this.contentLibrary = contentLibrary;
    this.catalog = catalog;
    this.portal = portal;
    this.storage = storage;
    this.properties = properties;
  }

  @Transactional
  public InitiateResponse initiate(AuthenticatedUser user, InitiateRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    FairylandProperties.VideoUpload config = properties.getVideoUpload();
    validateVideo(body.fileName(), body.contentType(), body.fileSize(), config);
    boolean toLibrary = Boolean.TRUE.equals(body.contentLibrary());
    boolean toCatalog = body.catalogCourseId() != null;
    if (toLibrary && toCatalog) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose either content library or catalog course upload");
    }

    long partSize = config.getPartSizeBytes();
    int totalParts = partCount(body.fileSize(), partSize);
    if (totalParts > 10_000) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Video is too large for multipart limits");
    }

    String safeName = MaterialService.safeName(body.fileName());
    String key;
    AppMenu menu = null;
    UploadTarget target;
    if (toCatalog) {
      UUID courseId = body.catalogCourseId();
      catalog.requireStaffCourseForUpload(user, courseId);
      key = "catalog/" + courseId + "/lessons/" + UUID.randomUUID() + "-" + safeName.replaceAll("[^a-zA-Z0-9._-]", "_");
      target = UploadTarget.CATALOG;
    } else if (toLibrary) {
      String prefix = properties.getMinio().getPrefix() == null ? "" : properties.getMinio().getPrefix();
      key = prefix + "content-library/" + UUID.randomUUID() + "-" + safeName;
      target = UploadTarget.CONTENT_LIBRARY;
    } else {
      if (body.menuId() == null) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "menuId is required unless contentLibrary or catalogCourseId is set");
      }
      menu = menus.require(body.menuId());
      key = menu.getS3Prefix() + "files/" + UUID.randomUUID() + "-" + safeName;
      target = UploadTarget.MENU;
    }
    MultipartUploadRef upload = storage.beginMultipartUpload(key, normalizeVideoType(body.contentType(), safeName));

    VideoUploadSession session = new VideoUploadSession();
    session.setUploadId(upload.uploadId());
    session.setS3Bucket(upload.bucket());
    session.setS3ObjectKey(upload.objectKey());
    session.setFileName(safeName);
    session.setFileSize(body.fileSize());
    session.setContentType(normalizeVideoType(body.contentType(), safeName));
    session.setPartSize(partSize);
    session.setTotalParts(totalParts);
    session.setTeacherId(user.id());
    session.setUploadTarget(target);
    session.setMenuId(menu == null ? null : menu.getId());
    session.setCatalogSubjectId(body.catalogSubjectId());
    session.setCatalogCourseId(body.catalogCourseId());
    session.setCatalogChapterId(body.catalogChapterId());
    session.setCatalogPreview(Boolean.TRUE.equals(body.preview()));
    session.setCatalogPublish(body.publish() == null || Boolean.TRUE.equals(body.publish()));
    session.setTitle(titleOrName(body.title(), safeName));
    session.setDescription(cleanDescription(body.description()));
    session.setStatus(VideoUploadSessionStatus.IN_PROGRESS);
    sessions.save(session);

    seedPendingParts(session);

    return new InitiateResponse(
        session.getId(),
        session.getUploadId(),
        session.getS3ObjectKey(),
        session.getS3Bucket(),
        partSize,
        totalParts,
        config.getParallelParts(),
        config.getPresignMinutes(),
        config.getRetryAttempts());
  }

  @Transactional(readOnly = true)
  public PartUrlsResponse partUrls(AuthenticatedUser user, PartUrlsRequest body) {
    VideoUploadSession session = requireActiveSession(user, body.sessionId());
    Duration expiry = Duration.ofMinutes(properties.getVideoUpload().getPresignMinutes());
    List<PartUrlItem> urls = new ArrayList<>();
    for (Integer partNumber : body.partNumbers()) {
      validatePartNumber(session, partNumber);
      String url = storage.presignUploadPart(session.getS3ObjectKey(), session.getUploadId(), partNumber, expiry);
      urls.add(new PartUrlItem(partNumber, url));
    }
    return new PartUrlsResponse(session.getId(), urls);
  }

  @Transactional
  public CompleteResponse complete(AuthenticatedUser user, CompleteRequest body) {
    VideoUploadSession session = requireOwned(user, body.sessionId());
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED && session.getContentLibraryId() != null) {
      ContentLibraryItemView libraryItem =
          contentLibrary.toView(contentLibrary.require(session.getContentLibraryId()));
      return new CompleteResponse(session.getId(), null, libraryItem, null);
    }
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED && session.getCatalogLessonId() != null) {
      return new CompleteResponse(session.getId(), null, null, catalog.lessonViewForStaff(user, session.getCatalogLessonId()));
    }
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED && session.getMenuFileId() != null) {
      return new CompleteResponse(session.getId(), menus.menuFileResponse(session.getMenuFileId()), null, null);
    }
    if (session.getStatus() == VideoUploadSessionStatus.ABORTED) {
      throw new ApiException(HttpStatus.CONFLICT, "This upload was cancelled");
    }

    List<ListedPart> s3Parts = storage.listUploadedParts(session.getS3ObjectKey(), session.getUploadId());
    if (s3Parts.size() < session.getTotalParts()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Some chunks are still missing. Resume the upload before finishing.");
    }
    verifyPartSizes(session, s3Parts);
    syncPartsFromS3(session, s3Parts);

    var stored = storage.completeMultipartUpload(session.getS3ObjectKey(), session.getUploadId(), s3Parts);
    session.setStatus(VideoUploadSessionStatus.COMPLETED);
    session.setCompletedAt(Instant.now());

    if (session.getUploadTarget() == UploadTarget.CONTENT_LIBRARY) {
      ContentLibraryItemView libraryItem = contentLibrary.registerFromUpload(user, session, stored);
      session.setContentLibraryId(libraryItem.id());
      sessions.save(session);
      return new CompleteResponse(session.getId(), null, libraryItem, null);
    }

    if (session.getUploadTarget() == UploadTarget.CATALOG) {
      UUID courseId = session.getCatalogCourseId();
      if (courseId == null) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Catalog course is missing on this upload");
      }
      LessonView lesson = catalog.registerMultipartLesson(
          user,
          courseId,
          session.getCatalogChapterId(),
          session.getTitle(),
          session.getDescription(),
          session.isCatalogPreview(),
          session.isCatalogPublish(),
          stored.objectKey());
      session.setCatalogLessonId(lesson.id());
      sessions.save(session);
      return new CompleteResponse(session.getId(), null, null, lesson);
    }

    MenuFileResponse saved = menus.registerStoredVideo(
        user,
        session.getMenuId(),
        session.getTitle(),
        session.getDescription(),
        session.getFileName(),
        session.getContentType(),
        session.getFileSize(),
        stored);
    portal.notifyMenuVideo(user, saved);
    session.setMenuFileId(saved.id());
    sessions.save(session);

    return new CompleteResponse(session.getId(), saved, null, null);
  }

  @Transactional(readOnly = true)
  public UploadStatusResponse status(AuthenticatedUser user, UUID sessionId) {
    VideoUploadSession session = requireOwned(user, sessionId);
    List<Integer> uploaded = new ArrayList<>();
    long uploadedBytes = 0;
    if (session.getStatus() != VideoUploadSessionStatus.ABORTED
        && session.getStatus() != VideoUploadSessionStatus.COMPLETED) {
      List<VideoUploadPart> dbRows = parts.findBySessionIdOrderByPartNumberAsc(session.getId());
      long dbUploadedCount = dbRows.stream().filter(row -> "UPLOADED".equals(row.getStatus())).count();
      boolean useDbOnly = dbUploadedCount > 0 && dbUploadedCount < session.getTotalParts();
      if (useDbOnly) {
        for (VideoUploadPart row : dbRows) {
          if ("UPLOADED".equals(row.getStatus())) {
            uploaded.add(row.getPartNumber());
            uploadedBytes += row.getPartSize();
          }
        }
      } else {
        try {
          for (ListedPart part : storage.listUploadedParts(session.getS3ObjectKey(), session.getUploadId())) {
            uploaded.add(part.partNumber());
            uploadedBytes += part.sizeBytes() > 0 ? part.sizeBytes() : partSizeFor(session, part.partNumber());
          }
        } catch (ApiException ignored) {
          for (VideoUploadPart row : dbRows) {
            if ("UPLOADED".equals(row.getStatus())) {
              uploaded.add(row.getPartNumber());
              uploadedBytes += row.getPartSize();
            }
          }
        }
      }
    }
    Set<Integer> missing = new LinkedHashSet<>();
    for (int i = 1; i <= session.getTotalParts(); i++) {
      if (!uploaded.contains(i)) {
        missing.add(i);
      }
    }
    return new UploadStatusResponse(
        session.getId(),
        session.getStatus().name(),
        session.getTotalParts(),
        uploaded.size(),
        List.copyOf(missing),
        uploadedBytes,
        session.getFileSize(),
        session.getPartSize(),
        properties.getVideoUpload().getParallelParts(),
        session.getFileName(),
        session.getMenuFileId());
  }

  @Transactional
  public PartUrlsResponse resume(AuthenticatedUser user, ResumeRequest body) {
    VideoUploadSession session = requireOwned(user, body.sessionId());
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED) {
      throw new ApiException(HttpStatus.CONFLICT, "This upload is already complete");
    }
    if (session.getStatus() == VideoUploadSessionStatus.ABORTED) {
      throw new ApiException(HttpStatus.CONFLICT, "This upload was cancelled");
    }
    session.setStatus(VideoUploadSessionStatus.IN_PROGRESS);
    sessions.save(session);

    Set<Integer> uploaded = new HashSet<>();
    for (ListedPart part : storage.listUploadedParts(session.getS3ObjectKey(), session.getUploadId())) {
      uploaded.add(part.partNumber());
    }
    syncPartsFromS3(session, storage.listUploadedParts(session.getS3ObjectKey(), session.getUploadId()));

    List<Integer> requested = body.partNumbers() == null || body.partNumbers().isEmpty()
        ? missingPartNumbers(session, uploaded)
        : body.partNumbers();
    List<Integer> toSign = new ArrayList<>();
    for (Integer partNumber : requested) {
      validatePartNumber(session, partNumber);
      if (!uploaded.contains(partNumber)) {
        toSign.add(partNumber);
      }
    }
    return partUrls(user, new PartUrlsRequest(session.getId(), toSign));
  }

  @Transactional
  public void uploadPart(AuthenticatedUser user, UUID sessionId, int partNumber, InputStream body, long contentLength) {
    VideoUploadSession session = requireActiveSession(user, sessionId);
    validatePartNumber(session, partNumber);
    long expected = partSizeFor(session, partNumber);
    if (contentLength != expected) {
      throw new ApiException(
          HttpStatus.BAD_REQUEST,
          "Chunk size must be " + expected + " bytes (got " + contentLength + ")");
    }
    String etag = storage.uploadPart(session.getS3ObjectKey(), session.getUploadId(), partNumber, body, contentLength);
    VideoUploadPart row = parts.findBySessionIdOrderByPartNumberAsc(session.getId()).stream()
        .filter(item -> item.getPartNumber() == partNumber)
        .findFirst()
        .orElseGet(() -> {
          VideoUploadPart created = new VideoUploadPart();
          created.setSessionId(session.getId());
          created.setPartNumber(partNumber);
          created.setPartSize(expected);
          return created;
        });
    row.setEtag(etag);
    row.setStatus("UPLOADED");
    row.setUploadedAt(Instant.now());
    parts.save(row);
    session.setStatus(VideoUploadSessionStatus.IN_PROGRESS);
    sessions.save(session);
  }

  @Transactional
  public void abort(AuthenticatedUser user, AbortRequest body) {
    VideoUploadSession session = requireOwned(user, body.sessionId());
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED) {
      throw new ApiException(HttpStatus.CONFLICT, "A completed upload cannot be cancelled");
    }
    storage.abortMultipartUpload(session.getS3ObjectKey(), session.getUploadId());
    session.setStatus(VideoUploadSessionStatus.ABORTED);
    sessions.save(session);
  }

  private void seedPendingParts(VideoUploadSession session) {
    for (int partNumber = 1; partNumber <= session.getTotalParts(); partNumber++) {
      VideoUploadPart row = new VideoUploadPart();
      row.setSessionId(session.getId());
      row.setPartNumber(partNumber);
      row.setPartSize(partSizeFor(session, partNumber));
      row.setStatus("PENDING");
      parts.save(row);
    }
  }

  private void syncPartsFromS3(VideoUploadSession session, List<ListedPart> s3Parts) {
    List<VideoUploadPart> rows = parts.findBySessionIdOrderByPartNumberAsc(session.getId());
    for (ListedPart s3Part : s3Parts) {
      VideoUploadPart row = rows.stream()
          .filter(item -> item.getPartNumber() == s3Part.partNumber())
          .findFirst()
          .orElseGet(() -> {
            VideoUploadPart created = new VideoUploadPart();
            created.setSessionId(session.getId());
            created.setPartNumber(s3Part.partNumber());
            created.setPartSize(partSizeFor(session, s3Part.partNumber()));
            return created;
          });
      row.setEtag(s3Part.etag());
      row.setStatus("UPLOADED");
      row.setUploadedAt(Instant.now());
      parts.save(row);
    }
  }

  private void verifyPartSizes(VideoUploadSession session, List<ListedPart> s3Parts) {
    if (s3Parts.size() != session.getTotalParts()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Uploaded chunk count does not match the file size");
    }
    for (ListedPart part : s3Parts) {
      long expected = partSizeFor(session, part.partNumber());
      if (part.sizeBytes() > 0 && part.sizeBytes() != expected && part.partNumber() < session.getTotalParts()) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Chunk " + part.partNumber() + " has an unexpected size");
      }
    }
  }

  private static List<Integer> missingPartNumbers(VideoUploadSession session, Set<Integer> uploaded) {
    List<Integer> missing = new ArrayList<>();
    for (int i = 1; i <= session.getTotalParts(); i++) {
      if (!uploaded.contains(i)) {
        missing.add(i);
      }
    }
    return missing;
  }

  private static long partSizeFor(VideoUploadSession session, int partNumber) {
    if (partNumber < session.getTotalParts()) {
      return session.getPartSize();
    }
    long consumed = session.getPartSize() * (long) (session.getTotalParts() - 1);
    long remainder = session.getFileSize() - consumed;
    return remainder > 0 ? remainder : session.getPartSize();
  }

  private static int partCount(long fileSize, long partSize) {
    return (int) ((fileSize + partSize - 1) / partSize);
  }

  private VideoUploadSession requireOwned(AuthenticatedUser user, UUID sessionId) {
    AccessGuard.requireTeacherOrAdmin(user);
    return sessions.findByIdAndTeacherId(sessionId, user.id())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Upload session not found"));
  }

  private VideoUploadSession requireActiveSession(AuthenticatedUser user, UUID sessionId) {
    VideoUploadSession session = requireOwned(user, sessionId);
    if (session.getStatus() == VideoUploadSessionStatus.ABORTED) {
      throw new ApiException(HttpStatus.CONFLICT, "This upload was cancelled");
    }
    if (session.getStatus() == VideoUploadSessionStatus.COMPLETED) {
      throw new ApiException(HttpStatus.CONFLICT, "This upload is already complete");
    }
    return session;
  }

  private static void validatePartNumber(VideoUploadSession session, int partNumber) {
    if (partNumber < 1 || partNumber > session.getTotalParts()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid chunk number");
    }
  }

  private static void validateVideo(String fileName, String contentType, long fileSize, FairylandProperties.VideoUpload config) {
    if (fileSize <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "File size is required");
    }
    if (fileSize > config.getMaxBytes()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Video exceeds the maximum allowed size (5 GB)");
    }
    String extension = extensionOf(fileName);
    Set<String> allowed = allowedExtensions(config.getAllowedExtensions());
    if (!allowed.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Unsupported video format");
    }
    if (contentType != null && !contentType.isBlank() && !contentType.toLowerCase(Locale.ROOT).startsWith("video/")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a video file");
    }
  }

  private static Set<String> allowedExtensions(String raw) {
    Set<String> out = new HashSet<>();
    for (String piece : raw.split(",")) {
      if (!piece.isBlank()) {
        out.add(piece.trim().toLowerCase(Locale.ROOT));
      }
    }
    return out;
  }

  private static String extensionOf(String fileName) {
    int dot = fileName == null ? -1 : fileName.lastIndexOf('.');
    return dot < 0 ? "" : fileName.substring(dot + 1).toLowerCase(Locale.ROOT);
  }

  private static String normalizeVideoType(String contentType, String fileName) {
    if (contentType != null && !contentType.isBlank()) {
      return contentType;
    }
    return switch (extensionOf(fileName)) {
      case "mov" -> "video/quicktime";
      case "webm" -> "video/webm";
      case "mkv" -> "video/x-matroska";
      case "avi" -> "video/x-msvideo";
      default -> "video/mp4";
    };
  }

  private static String cleanDescription(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    String description = raw.trim();
    return description.length() > 1000 ? description.substring(0, 1000) : description;
  }

  private static String titleOrName(String title, String fileName) {
    if (title != null && !title.isBlank()) {
      String value = title.trim();
      return value.length() > 255 ? value.substring(0, 255) : value;
    }
    int dot = fileName.lastIndexOf('.');
    return dot < 0 ? fileName : fileName.substring(0, dot);
  }
}