package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.events.DomainEvents;
import com.fairyland.common.events.DomainEvents.VideoPublishedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StorageStatus;
import com.fairyland.common.storage.StoredFile;
import com.fairyland.common.storage.StoredObject;
import com.fairyland.academic.dto.AcademicDtos.PlayUrlResponse;
import com.fairyland.academic.dto.AcademicDtos.StorageStatusResponse;
import com.fairyland.academic.domain.ContentFolder;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.Material;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.CourseSummary;
import com.fairyland.academic.dto.AcademicDtos.MaterialResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoGroupResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoLinkResponse;
import com.fairyland.academic.repo.ContentFolderRepository;
import com.fairyland.academic.repo.MaterialRepository;
import com.fairyland.academic.repo.StoredFileRepository;
import com.fairyland.academic.repo.SubjectRepository;
import java.io.InputStream;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class MaterialService {
  private static final Set<String> IMAGES = Set.of("jpg", "jpeg", "png", "gif", "webp");

  private static final Set<String> ALLOWED = Set.of(
      "pdf", "jpg", "jpeg", "png", "gif", "webp",
      "mp4", "mov", "webm", "mkv", "avi", "m4v",
      "mp3", "wav", "doc", "docx", "ppt", "pptx", "txt");

  private final MaterialRepository materials;
  private final StoredFileRepository storedFiles;
  private final ContentFolderRepository folders;
  private final SubjectRepository subjects;
  private final CourseService courses;
  private final AccessService access;
  private final ObjectStorage storage;
  private final EventPublisher events;

  @Autowired
  public MaterialService(
      MaterialRepository materials,
      StoredFileRepository storedFiles,
      ContentFolderRepository folders,
      SubjectRepository subjects,
      CourseService courses,
      AccessService access,
      ObjectStorage storage,
      EventPublisher events) {
    this.materials = materials;
    this.storedFiles = storedFiles;
    this.folders = folders;
    this.subjects = subjects;
    this.courses = courses;
    this.access = access;
    this.storage = storage;
    this.events = events;
  }

  public List<MaterialResponse> list(AuthenticatedUser user, UUID subjectId) {
    Subject subject = courses.requireSubject(subjectId);
    Course course = access.requireCourse(subject.getCourseId());
    if (!canSee(user, course)) {
      return List.of();
    }
    return materials.findBySubjectIdOrderByCreatedAtDesc(subjectId).stream().map(MaterialService::toResponse).toList();
  }

  public StorageStatusResponse storageStatus() {
    StorageStatus status = storage.status();
    return new StorageStatusResponse(
        status.connected(),
        status.bucket(),
        status.prefix(),
        status.backend(),
        status.message());
  }

  public List<VideoGroupResponse> links(AuthenticatedUser user) {
    List<UUID> courseIds = courses.mine(user).stream()
        .filter(course -> user.role().isAdmin() || "ACTIVE".equals(course.access()))
        .map(CourseSummary::id)
        .toList();
    if (courseIds.isEmpty()) {
      return List.of();
    }
    List<Material> videos = materials.findByCourseIdInOrderByCreatedAtDesc(courseIds).stream().filter(MaterialService::isVideo).toList();
    Map<UUID, Subject> subjectById = new LinkedHashMap<>();
    for (Subject subject : subjects.findAllById(videos.stream().map(Material::getSubjectId).distinct().toList())) {
      subjectById.put(subject.getId(), subject);
    }
    Map<UUID, ContentFolder> folderById = new LinkedHashMap<>();
    List<UUID> folderIds = videos.stream().map(Material::getFolderId).filter(id -> id != null).distinct().toList();
    if (!folderIds.isEmpty()) {
      for (ContentFolder folder : folders.findAllById(folderIds)) {
        folderById.put(folder.getId(), folder);
      }
    }
    Map<UUID, String> courseTitles = new LinkedHashMap<>();
    for (CourseSummary course : courses.mine(user)) {
      courseTitles.put(course.id(), course.title());
    }
    Map<String, List<Material>> grouped = new LinkedHashMap<>();
    for (Material video : videos) {
      String key = video.getSubjectId() + ":" + (video.getFolderId() == null ? "videos" : video.getFolderId());
      grouped.computeIfAbsent(key, ignored -> new ArrayList<>()).add(video);
    }
    List<VideoGroupResponse> result = new ArrayList<>();
    for (List<Material> group : grouped.values()) {
      Material first = group.get(0);
      Subject subject = subjectById.get(first.getSubjectId());
      ContentFolder folder = first.getFolderId() == null ? null : folderById.get(first.getFolderId());
      result.add(new VideoGroupResponse(
          courseTitles.getOrDefault(first.getCourseId(), "Course"),
          subject == null ? "Subject" : subject.getTitle(),
          folder == null ? "Videos" : folder.getName(),
          group.stream().map(MaterialService::toLink).toList()));
    }
    return result;
  }

  @Transactional
  public MaterialResponse upload(AuthenticatedUser user, UUID subjectId, UUID folderId, String title, String description, MultipartFile file, MultipartFile image) {
    Subject subject = courses.requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    if (file == null || file.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a file");
    }
    String filename = safeName(file.getOriginalFilename());
    requireAllowed(filename);
    ContentFolder folder = null;
    if (folderId != null) {
      folder = folders.findById(folderId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Folder not found"));
      if (!folder.getSubjectId().equals(subjectId)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That folder is not in this subject");
      }
    }
    String directory = folder == null
        ? "courses/" + subject.getCourseId() + "/subjects/" + subjectId + "/" + (videoFile(filename, contentType(file)) ? "videos/" : "files/")
        : folder.getS3Prefix();
    String key = directory + UUID.randomUUID() + "-" + filename;
    StoredObject stored;
    try (InputStream input = file.getInputStream()) {
      stored = storage.put(key, input, file.getSize(), contentType(file));
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the file");
    }
    StoredFile catalog = catalog(stored, filename, contentType(file), file.getSize(), user.id(), videoFile(filename, contentType(file)) ? "VIDEO" : kind(contentType(file)));
    Material material = new Material();
    material.setCourseId(subject.getCourseId());
    material.setSubjectId(subjectId);
    material.setFolderId(folder == null ? null : folder.getId());
    String display = description == null || description.isBlank() ? (title == null || title.isBlank() ? filename : title.trim()) : description.trim();
    if (display.length() > 1000) {
      display = display.substring(0, 1000);
    }
    material.setTitle(title == null || title.isBlank() ? display : title.trim());
    material.setDescription(display);
    material.setFileName(filename);
    material.setObjectKey(stored.objectKey());
    material.setBucket(stored.bucket());
    material.setS3Location(stored.s3Location());
    material.setStoredFileId(catalog.getId());
    material.setContentType(contentType(file));
    material.setSizeBytes(file.getSize());
    material.setUploadedBy(user.id());
    if (image != null && !image.isEmpty()) {
      String imageName = safeName(image.getOriginalFilename());
      requireImage(imageName);
      String coverKey = directory + "covers/" + UUID.randomUUID() + "-" + imageName;
      StoredObject cover;
      try (InputStream input = image.getInputStream()) {
        cover = storage.put(coverKey, input, image.getSize(), contentType(image));
      } catch (ApiException ex) {
        throw ex;
      } catch (Exception ex) {
        throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the image");
      }
      StoredFile coverRow = catalog(cover, imageName, contentType(image), image.getSize(), user.id(), "IMAGE");
      material.setCoverBucket(cover.bucket());
      material.setCoverObjectKey(cover.objectKey());
      material.setCoverS3Location(cover.s3Location());
      material.setCoverContentType(contentType(image));
      material.setCoverStoredFileId(coverRow.getId());
    }
    Material saved = materials.save(material);
    if (videoFile(filename, contentType(file))) {
      List<UUID> recipients = new ArrayList<>(courses.recipientIds(subject.getCourseId()));
      recipients.remove(user.id());
      if (!recipients.isEmpty()) {
        try {
          events.publish(
              DomainEvents.VIDEO_PUBLISHED,
              new VideoPublishedEvent(
                  saved.getId(),
                  saved.getTitle(),
                  subject.getTitle(),
                  courseTitle(subject.getCourseId()),
                  recipients));
        } catch (Exception ignored) {
          // Upload already saved; notification is best-effort.
        }
      }
    }
    return toResponse(saved);
  }

  public Material open(AuthenticatedUser user, UUID id) {
    Material material = materials.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "File not found"));
    Course course = access.requireCourse(material.getCourseId());
    if (user.role() == Role.STUDENT) {
      access.requireActiveStudent(user, course);
    } else if (user.role() == Role.TEACHER) {
      access.requireManager(user, course.getId());
    }
    return material;
  }

  public InputStream stream(Material material) {
    return storage.get(material.getObjectKey());
  }

  public InputStream streamRange(Material material, long start, long endInclusive) {
    return storage.getRange(material.getObjectKey(), start, endInclusive);
  }

  public PlayUrlResponse playUrl(AuthenticatedUser user, UUID id) {
    Material material = open(user, id);
    if (!isVideo(material)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This file is not a video");
    }
    String url = storage.presignedGetUrl(material.getObjectKey(), Duration.ofHours(6))
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_GATEWAY, "Could not open this video from S3"));
    return new PlayUrlResponse(url, material.getS3Location(), material.getContentType(), material.getTitle());
  }

  public InputStream cover(Material material) {
    if (material.getCoverObjectKey() == null || material.getCoverObjectKey().isBlank()) {
      throw new ApiException(HttpStatus.NOT_FOUND, "This video has no image");
    }
    return storage.get(material.getCoverObjectKey());
  }

  private boolean canSee(AuthenticatedUser user, Course course) {
    AccessState state = access.stateFor(user, course);
    if (user.role().isAdmin() || user.role() == Role.TEACHER) {
      return state == AccessState.ACTIVE;
    }
    return state == AccessState.ACTIVE;
  }

  private StoredFile catalog(StoredObject stored, String fileName, String contentType, long sizeBytes, UUID uploadedBy, String kind) {
    StoredFile row = new StoredFile();
    row.setBucket(stored.bucket());
    row.setObjectKey(stored.objectKey());
    row.setS3Location(stored.s3Location());
    row.setFileName(fileName);
    row.setContentType(contentType);
    row.setSizeBytes(sizeBytes);
    row.setUploadedBy(uploadedBy);
    row.setKind(kind);
    return storedFiles.save(row);
  }

  static MaterialResponse toResponse(Material material) {
    return new MaterialResponse(
        material.getId(),
        material.getSubjectId(),
        material.getTitle(),
        material.getFileName(),
        material.getContentType(),
        material.getSizeBytes(),
        material.getBucket(),
        material.getS3Location(),
        material.getFolderId(),
        material.getDescription(),
        material.getCoverS3Location(),
        material.getCoverObjectKey() != null,
        material.getCreatedAt());
  }

  private static VideoLinkResponse toLink(Material material) {
    String name = material.getDescription() == null || material.getDescription().isBlank() ? material.getTitle() : material.getDescription();
    return new VideoLinkResponse(
        material.getId(),
        name,
        name,
        material.getS3Location(),
        material.getCoverObjectKey() != null,
        material.getSizeBytes(),
        material.getContentType() == null ? "" : material.getContentType());
  }

  public static boolean isVideoMaterial(Material material) {
    return videoFile(material.getFileName(), material.getContentType() == null ? "" : material.getContentType());
  }

  private static boolean isVideo(Material material) {
    return isVideoMaterial(material);
  }

  private static void requireImage(String filename) {
    int dot = filename.lastIndexOf('.');
    String extension = dot < 0 ? "" : filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!IMAGES.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, or WebP image");
    }
  }

  private static void requireAllowed(String filename) {
    int dot = filename.lastIndexOf('.');
    String extension = dot < 0 ? "" : filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!ALLOWED.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Upload a video, PDF, image, or document");
    }
  }

  private static boolean videoFile(String filename, String contentType) {
    if (contentType.startsWith("video/")) {
      return true;
    }
    int dot = filename.lastIndexOf('.');
    String extension = dot < 0 ? "" : filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    return Set.of("mp4", "mov", "webm", "mkv", "avi", "m4v").contains(extension);
  }

  private static String kind(String contentType) {
    if (contentType.startsWith("video/")) {
      return "VIDEO";
    }
    if (contentType.startsWith("image/")) {
      return "IMAGE";
    }
    return "FILE";
  }

  private String courseTitle(UUID courseId) {
    try {
      return access.requireCourse(courseId).getTitle();
    } catch (Exception ignored) {
      return "Course";
    }
  }

  static String safeName(String original) {
    String name = (original == null || original.isBlank()) ? "file" : Path.of(original).getFileName().toString();
    name = name.replaceAll("[^A-Za-z0-9._-]", "_");
    return name.isBlank() ? "file" : name;
  }

  private static String contentType(MultipartFile file) {
    return file.getContentType() == null || file.getContentType().isBlank()
        ? "application/octet-stream"
        : file.getContentType();
  }
}
