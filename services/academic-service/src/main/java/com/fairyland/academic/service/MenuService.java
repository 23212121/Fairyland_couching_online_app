package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.AppMenu;
import com.fairyland.academic.domain.MenuFile;
import com.fairyland.academic.domain.MenuFileLog;
import com.fairyland.academic.dto.AcademicDtos.MenuActivityResponse;
import com.fairyland.academic.dto.AcademicDtos.PlayUrlResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuDetailResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuResponse;
import com.fairyland.academic.dto.AcademicDtos.SyllabusClassResponse;
import com.fairyland.academic.repo.AppMenuRepository;
import com.fairyland.academic.repo.MenuFileLogRepository;
import com.fairyland.academic.repo.MenuFileRepository;
import com.fairyland.academic.repo.StoredFileRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.FairylandObjectStorage;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StoredFile;
import com.fairyland.common.storage.StoredObject;
import java.io.InputStream;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class MenuService {
  public static final String PORTAL_VIDEO_MENU_NAME = "Portal videos";
  /** Folders for video upload / school sidebar — not shown in Study menus picker. */
  private static final Set<String> SYSTEM_MENU_CLASS_TAGS = Set.of("VIDEO_LIBRARY", "SCHOOL_NAV");
  private static final int MAX_DEPTH = 8;
  private static final Set<String> IMAGES = Set.of("jpg", "jpeg", "png", "gif", "webp");
  private static final Set<String> FILES = Set.of("pdf", "mp4", "mov", "webm", "mkv", "avi", "m4v", "doc", "docx", "ppt", "pptx", "txt");

  private final AppMenuRepository menus;
  private final MenuFileRepository files;
  private final MenuFileLogRepository logs;
  private final StoredFileRepository storedFiles;
  private final FairylandObjectStorage fairylandStorage;

  @Autowired
  public MenuService(
      AppMenuRepository menus,
      MenuFileRepository files,
      MenuFileLogRepository logs,
      StoredFileRepository storedFiles,
      FairylandObjectStorage fairylandStorage) {
    this.menus = menus;
    this.files = files;
    this.logs = logs;
    this.storedFiles = storedFiles;
    this.fairylandStorage = fairylandStorage;
  }

  private ObjectStorage mediaStorage(String kind) {
    return fairylandStorage.forMediaKind(kind);
  }

  public List<MenuResponse> list(UUID parentId, String className) {
    if (parentId != null) {
      require(parentId);
      return children(parentId);
    }
    if (className != null && !className.isBlank()) {
      return menus.findByParentIdIsNullAndClassNameOrderBySortOrderAscNameAsc(className.trim()).stream()
          .map(this::toResponse)
          .toList();
    }
    return children(null);
  }

  public List<MenuResponse> options() {
    return menus.findAll().stream()
        .filter(menu -> !isSystemMenuTree(menu))
        .sorted(Comparator.comparing(AppMenu::getPathLabel, String.CASE_INSENSITIVE_ORDER))
        .map(this::toResponse)
        .toList();
  }

  public List<MenuFileResponse> videoLibrary() {
    return videoFiles().stream().map(MenuService::toFile).toList();
  }

  public List<MenuFile> videoFiles() {
    return files.findByKindOrderByCreatedAtDesc("VIDEO");
  }

  /** Shared folder for portal-wide video uploads (all roles can watch). */
  @Transactional
  public UUID ensurePortalVideoMenu(AuthenticatedUser user) {
    requireEditor(user);
    Optional<AppMenu> existing = menus.findByParentIdIsNullAndNameIgnoreCase(PORTAL_VIDEO_MENU_NAME);
    if (existing.isPresent()) {
      return existing.get().getId();
    }
    MenuResponse created =
        create(user, null, PORTAL_VIDEO_MENU_NAME, "Videos uploaded for every portal", null, null, false, null);
    return created.id();
  }

  public List<SyllabusClassResponse> syllabus() {
    Map<UUID, AppMenu> byId = new HashMap<>();
    for (AppMenu menu : menus.findAll()) {
      byId.put(menu.getId(), menu);
    }
    List<SyllabusClassResponse> classes = new ArrayList<>();
    for (int number = 1; number <= 12; number++) {
      final int classNumber = number;
      String className = "Class " + classNumber;
      List<MenuResponse> related = byId.values().stream()
          .filter(menu -> belongs(menu, classNumber, byId) && !className.equalsIgnoreCase(menu.getName()))
          .sorted(Comparator.comparing(AppMenu::getPathLabel, String.CASE_INSENSITIVE_ORDER))
          .map(this::toResponse)
          .toList();
      classes.add(new SyllabusClassResponse(className, related));
    }
    return classes;
  }

  public MenuDetailResponse open(UUID id) {
    AppMenu menu = require(id);
    return new MenuDetailResponse(toResponse(menu), breadcrumbs(menu), children(menu.getId()), fileResponses(menu.getId()));
  }

  @Transactional
  public MenuResponse create(
      AuthenticatedUser user,
      UUID parentId,
      String rawName,
      String rawDescription,
      String rawClassName,
      String rawRoutePath,
      boolean showDescription,
      MultipartFile image) {
    requireEditor(user);
    String name = cleanName(rawName);
    AppMenu parent = parentId == null ? null : require(parentId);
    int depth = parent == null ? 0 : parent.getDepth() + 1;
    if (depth >= MAX_DEPTH) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This menu is already nested as deep as a class, subject, chapter, and topics allow");
    }
    boolean taken = parent == null
        ? menus.findByParentIdIsNullAndNameIgnoreCase(name).isPresent()
        : menus.findByParentIdAndNameIgnoreCase(parent.getId(), name).isPresent();
    if (taken) {
      throw new ApiException(HttpStatus.CONFLICT, "A menu with that name is already here");
    }
    String description = cleanDescription(rawDescription);
    UUID id = UUID.randomUUID();
    String prefix = "menus/" + id + "/";
    StoredObject folder = fairylandStorage.video().putFolder(prefix);
    AppMenu menu = new AppMenu();
    menu.setId(id);
    menu.setParentId(parent == null ? null : parent.getId());
    menu.setName(name);
    menu.setDescription(description);
    menu.setClassName(cleanClass(rawClassName, parent));
    menu.setRoutePath(cleanRoutePath(rawRoutePath));
    menu.setShowDescription(showDescription && description != null);
    menu.setSortOrder(nextSort(parentId));
    menu.setDepth(depth);
    menu.setPathLabel(parent == null ? name : parent.getPathLabel() + " / " + name);
    menu.setS3Prefix(prefix);
    menu.setBucket(folder.bucket());
    menu.setS3Location(folder.s3Location());
    menu.setCreatedBy(user.id());
    if (image != null && !image.isEmpty()) {
      attachImage(menu, image, user);
    }
    return toResponse(menus.save(menu));
  }

  @Transactional
  public MenuResponse update(AuthenticatedUser user, UUID id, com.fairyland.academic.dto.AcademicDtos.MenuUpdateRequest body) {
    requireEditor(user);
    AppMenu menu = require(id);
    if (body.name() != null && !body.name().isBlank()) {
      menu.setName(cleanName(body.name()));
    }
    if (body.description() != null) {
      menu.setDescription(cleanDescription(body.description()));
    }
    if (body.routePath() != null) {
      menu.setRoutePath(cleanRoutePath(body.routePath()));
    }
    menu.setUpdatedAt(java.time.Instant.now());
    return toResponse(menus.save(menu));
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    requireEditor(user);
    AppMenu menu = require(id);
    if (menus.existsByParentId(id) || files.existsByMenuId(id)) {
      throw new ApiException(HttpStatus.CONFLICT, "Remove the menus and files inside this one first");
    }
    menus.delete(menu);
  }

  @Transactional
  public MenuFileResponse registerStoredVideo(
      AuthenticatedUser user,
      UUID menuId,
      String title,
      String description,
      String fileName,
      String contentType,
      long sizeBytes,
      StoredObject stored) {
    requireEditor(user);
    AppMenu menu = require(menuId);
    String filename = MaterialService.safeName(fileName);
    StoredFile catalog = catalog(stored, filename, contentType, sizeBytes, user.id(), "VIDEO");
    MenuFile row = new MenuFile();
    row.setMenuId(menu.getId());
    row.setMenuPath(menu.getPathLabel());
    String display = title == null || title.isBlank() ? filename : title.trim();
    row.setTitle(display.length() > 255 ? display.substring(0, 255) : display);
    row.setDescription(cleanDescription(description));
    row.setFileName(filename);
    row.setObjectKey(stored.objectKey());
    row.setBucket(stored.bucket());
    row.setS3Location(stored.s3Location());
    row.setStoredFileId(catalog.getId());
    row.setContentType(contentType == null || contentType.isBlank() ? "video/mp4" : contentType);
    row.setSizeBytes(sizeBytes);
    row.setKind("VIDEO");
    row.setUploadedBy(user.id());
    return toFile(files.save(row));
  }

  public MenuFileResponse menuFileResponse(UUID id) {
    return toFile(requireFile(id));
  }

  @Transactional
  public MenuFileResponse upload(AuthenticatedUser user, UUID menuId, String title, String description, MultipartFile file, MultipartFile image) {
    requireEditor(user);
    AppMenu menu = require(menuId);
    if (file == null || file.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a video or PDF");
    }
    String filename = MaterialService.safeName(file.getOriginalFilename());
    String kind = kind(filename, contentType(file));
    String key = menu.getS3Prefix() + "files/" + UUID.randomUUID() + "-" + filename;
    StoredObject stored;
    try (InputStream input = file.getInputStream()) {
      stored = mediaStorage(kind).put(key, input, file.getSize(), contentType(file));
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the file");
    }
    StoredFile catalog = catalog(stored, filename, contentType(file), file.getSize(), user.id(), kind);
    MenuFile row = new MenuFile();
    row.setMenuId(menu.getId());
    row.setMenuPath(menu.getPathLabel());
    String display = title == null || title.isBlank() ? filename : title.trim();
    row.setTitle(display.length() > 255 ? display.substring(0, 255) : display);
    row.setDescription(cleanDescription(description));
    row.setFileName(filename);
    row.setObjectKey(stored.objectKey());
    row.setBucket(stored.bucket());
    row.setS3Location(stored.s3Location());
    row.setStoredFileId(catalog.getId());
    row.setContentType(contentType(file));
    row.setSizeBytes(file.getSize());
    row.setKind(kind);
    row.setUploadedBy(user.id());
    if (image != null && !image.isEmpty()) {
      attachFileImage(row, menu, image, user);
    }
    return toFile(files.save(row));
  }

  @Transactional
  public MenuFile openFile(AuthenticatedUser user, UUID id) {
    MenuFile file = files.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "File not found"));
    MenuFileLog log = new MenuFileLog();
    log.setMenuFileId(file.getId());
    log.setMenuId(file.getMenuId());
    log.setMenuPath(file.getMenuPath());
    log.setFileTitle(file.getTitle());
    log.setUserId(user.id());
    log.setUserName(user.fullName() == null || user.fullName().isBlank() ? user.email() : user.fullName());
    log.setAction("DOWNLOAD");
    logs.save(log);
    return file;
  }

  public InputStream stream(MenuFile file) {
    return mediaStorage(file.getKind()).get(file.getObjectKey());
  }

  public InputStream streamRange(MenuFile file, long start, long endInclusive) {
    return mediaStorage(file.getKind()).getRange(file.getObjectKey(), start, endInclusive);
  }

  public PlayUrlResponse playUrl(AuthenticatedUser user, UUID id) {
    MenuFile file = openFile(user, id);
    if (!"VIDEO".equalsIgnoreCase(file.getKind())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This file is not a video");
    }
    String url = mediaStorage(file.getKind()).presignedGetUrl(file.getObjectKey(), Duration.ofHours(6))
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_GATEWAY, "Could not open this video from S3"));
    return new PlayUrlResponse(url, file.getS3Location(), file.getContentType(), file.getTitle());
  }

  public MenuFile requireFile(UUID id) {
    return files.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "File not found"));
  }

  public InputStream fileImage(MenuFile file) {
    if (file.getImageObjectKey() == null) {
      throw new ApiException(HttpStatus.NOT_FOUND, "This file has no image");
    }
    return fairylandStorage.documents().get(file.getImageObjectKey());
  }

  public InputStream image(AppMenu menu) {
    if (menu.getImageObjectKey() == null) {
      throw new ApiException(HttpStatus.NOT_FOUND, "This menu has no image");
    }
    return fairylandStorage.documents().get(menu.getImageObjectKey());
  }

  public AppMenu require(UUID id) {
    return menus.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Menu not found"));
  }

  public List<MenuActivityResponse> activity(AuthenticatedUser user, UUID menuId) {
    requireEditor(user);
    require(menuId);
    return logs.findTop30ByMenuIdOrderByCreatedAtDesc(menuId).stream()
        .map(log -> new MenuActivityResponse(log.getId(), log.getMenuPath(), log.getFileTitle(), log.getUserName(), log.getAction(), log.getCreatedAt()))
        .toList();
  }

  private List<MenuResponse> children(UUID parentId) {
    List<AppMenu> rows = parentId == null
        ? menus.findByParentIdIsNullOrderBySortOrderAscNameAsc()
        : menus.findByParentIdOrderBySortOrderAscNameAsc(parentId);
    return rows.stream()
        .filter(menu -> parentId != null || !isSystemMenuTree(menu))
        .map(this::toResponse)
        .toList();
  }

  /** Menus tagged VIDEO_LIBRARY / SCHOOL_NAV (and their descendants) are for upload/school nav only. */
  private boolean isSystemMenuTree(AppMenu menu) {
    AppMenu cursor = menu;
    for (int guard = 0; cursor != null && guard < MAX_DEPTH + 1; guard++) {
      String tag = cursor.getClassName();
      if (tag != null && !tag.isBlank()) {
        String normalized = tag.trim().toUpperCase(Locale.ROOT);
        if (SYSTEM_MENU_CLASS_TAGS.contains(normalized)) {
          return true;
        }
      }
      UUID parentId = cursor.getParentId();
      if (parentId == null) {
        return false;
      }
      cursor = menus.findById(parentId).orElse(null);
    }
    return false;
  }

  private List<MenuFileResponse> fileResponses(UUID menuId) {
    return files.findByMenuIdOrderByCreatedAtDesc(menuId).stream().map(MenuService::toFile).toList();
  }

  private List<MenuResponse> breadcrumbs(AppMenu current) {
    List<MenuResponse> path = new ArrayList<>();
    AppMenu cursor = current;
    int guard = 0;
    while (cursor != null && guard++ < MAX_DEPTH + 1) {
      path.add(0, toResponse(cursor));
      cursor = cursor.getParentId() == null ? null : menus.findById(cursor.getParentId()).orElse(null);
    }
    return path;
  }

  private int nextSort(UUID parentId) {
    List<AppMenu> rows = parentId == null
        ? menus.findByParentIdIsNullOrderBySortOrderAscNameAsc()
        : menus.findByParentIdOrderBySortOrderAscNameAsc(parentId);
    return rows.stream().mapToInt(AppMenu::getSortOrder).max().orElse(0) + 1;
  }

  private void attachImage(AppMenu menu, MultipartFile image, AuthenticatedUser user) {
    String imageName = MaterialService.safeName(image.getOriginalFilename());
    int dot = imageName.lastIndexOf('.');
    String extension = dot < 0 ? "" : imageName.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!IMAGES.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, WebP, or GIF image");
    }
    String key = menu.getS3Prefix() + "cover/" + UUID.randomUUID() + "-" + imageName;
    StoredObject stored;
    try (InputStream input = image.getInputStream()) {
      stored = fairylandStorage.documents().put(key, input, image.getSize(), contentType(image));
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the image");
    }
    StoredFile catalog = catalog(stored, imageName, contentType(image), image.getSize(), user.id(), "IMAGE");
    menu.setImageBucket(stored.bucket());
    menu.setImageObjectKey(stored.objectKey());
    menu.setImageS3Location(stored.s3Location());
    menu.setImageContentType(contentType(image));
    menu.setImageStoredFileId(catalog.getId());
  }

  private void attachFileImage(MenuFile row, AppMenu menu, MultipartFile image, AuthenticatedUser user) {
    String imageName = MaterialService.safeName(image.getOriginalFilename());
    int dot = imageName.lastIndexOf('.');
    String extension = dot < 0 ? "" : imageName.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!IMAGES.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, WebP, or GIF image");
    }
    String key = menu.getS3Prefix() + "covers/" + UUID.randomUUID() + "-" + imageName;
    StoredObject stored;
    try (InputStream input = image.getInputStream()) {
      stored = fairylandStorage.documents().put(key, input, image.getSize(), contentType(image));
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the image");
    }
    catalog(stored, imageName, contentType(image), image.getSize(), user.id(), "IMAGE");
    row.setImageBucket(stored.bucket());
    row.setImageObjectKey(stored.objectKey());
    row.setImageS3Location(stored.s3Location());
    row.setImageContentType(contentType(image));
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

  private MenuResponse toResponse(AppMenu menu) {
    return new MenuResponse(
        menu.getId(),
        menu.getParentId(),
        menu.getName(),
        menu.getDescription(),
        menu.isShowDescription(),
        menu.getClassName(),
        menu.getRoutePath(),
        menu.getPathLabel(),
        menu.getDepth(),
        menu.getS3Location(),
        menu.getImageObjectKey() != null,
        (int) menus.countByParentId(menu.getId()),
        (int) files.countByMenuId(menu.getId()),
        menu.getCreatedAt());
  }

  private static MenuFileResponse toFile(MenuFile file) {
    return new MenuFileResponse(
        file.getId(),
        file.getMenuId(),
        file.getMenuPath(),
        file.getTitle(),
        file.getDescription(),
        file.getFileName(),
        file.getContentType(),
        file.getKind(),
        file.getSizeBytes(),
        file.getS3Location(),
        file.getImageObjectKey() != null,
        file.getCreatedAt());
  }

  private boolean belongs(AppMenu menu, int number, Map<UUID, AppMenu> byId) {
    AppMenu cursor = menu;
    int guard = 0;
    String className = "Class " + number;
    while (cursor != null && guard++ < MAX_DEPTH + 1) {
      if (className.equalsIgnoreCase(cursor.getClassName()) || namesClass(cursor.getName(), number)) {
        return true;
      }
      cursor = cursor.getParentId() == null ? null : byId.get(cursor.getParentId());
    }
    return false;
  }

  private static boolean namesClass(String text, int number) {
    if (text == null || text.isBlank()) {
      return false;
    }
    String value = text.toLowerCase(Locale.ROOT);
    boolean mentions = value.contains("class") || value.contains("standard") || value.contains("std");
    return mentions && value.matches(".*(^|[^0-9])" + number + "([^0-9]|$).*");
  }

  private static String cleanClass(String raw, AppMenu parent) {
    if (raw == null || raw.isBlank()) {
      return parent == null ? null : parent.getClassName();
    }
    String value = raw.trim();
    if (value.matches("Class ([1-9]|1[0-2])")) {
      return value;
    }
    if (value.matches("[A-Z][A-Z0-9_]{0,31}")) {
      return value;
    }
    throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a class from Class 1 to Class 12, or a tag like SCHOOL_NAV");
  }

  private static String cleanRoutePath(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    String value = raw.trim();
    if (!value.startsWith("/")) {
      value = "/" + value;
    }
    if (value.length() > 500 || value.contains("..")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use an app path starting with /");
    }
    return value;
  }

  private static void requireEditor(AuthenticatedUser user) {
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only an admin or teacher can change menus");
    }
  }

  private static String cleanName(String raw) {
    String name = raw == null ? "" : raw.trim().replaceAll("\\s+", " ");
    if (name.isEmpty() || name.length() > 80 || name.contains("..") || name.indexOf('/') >= 0 || name.indexOf('\\') >= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a menu name with letters, numbers, spaces, or hyphens");
    }
    if (!name.matches("[A-Za-z0-9][A-Za-z0-9 ._-]*")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a menu name with letters, numbers, spaces, or hyphens");
    }
    return name;
  }

  private static String cleanDescription(String raw) {
    if (raw == null || raw.isBlank()) {
      return null;
    }
    String description = raw.trim();
    return description.length() > 1000 ? description.substring(0, 1000) : description;
  }

  private static String contentType(MultipartFile file) {
    String type = file.getContentType();
    return type == null || type.isBlank() ? "application/octet-stream" : type;
  }

  private static String kind(String filename, String contentType) {
    int dot = filename.lastIndexOf('.');
    String extension = dot < 0 ? "" : filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    if (!FILES.contains(extension)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Upload a video, PDF, or document");
    }
    if ("pdf".equals(extension) || "application/pdf".equals(contentType)) {
      return "PDF";
    }
    if (contentType.startsWith("video/") || Set.of("mp4", "mov", "webm", "mkv", "avi", "m4v").contains(extension)) {
      return "VIDEO";
    }
    return "FILE";
  }
}
