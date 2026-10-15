package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.ContentFolder;
import com.fairyland.academic.domain.Material;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.FolderResponse;
import com.fairyland.academic.dto.AcademicDtos.LibraryResponse;
import com.fairyland.academic.repo.ContentFolderRepository;
import com.fairyland.academic.repo.MaterialRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.StoredObject;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class FolderService {
  private final ContentFolderRepository folders;
  private final MaterialRepository materials;
  private final CourseService courses;
  private final AccessService access;
  private final ObjectStorage storage;

  @Autowired
  public FolderService(
      ContentFolderRepository folders,
      MaterialRepository materials,
      CourseService courses,
      AccessService access,
      ObjectStorage storage) {
    this.folders = folders;
    this.materials = materials;
    this.courses = courses;
    this.access = access;
    this.storage = storage;
  }

  public LibraryResponse library(AuthenticatedUser user, UUID subjectId, UUID folderId) {
    Subject subject = courses.requireSubject(subjectId);
    var course = access.requireCourse(subject.getCourseId());
    boolean locked = user.role() == Role.STUDENT && access.stateFor(user, course) != com.fairyland.common.AccessState.ACTIVE;
    if (user.role() == Role.TEACHER) {
      access.requireManager(user, course.getId());
    }
    ContentFolder current = folderId == null ? null : requireInSubject(folderId, subjectId);
    if (locked) {
      return new LibraryResponse(subjectId, folderId, title(current, subject), location(current, subject), true, breadcrumbs(current), List.of(), List.of());
    }
    List<ContentFolder> children = current == null
        ? folders.findBySubjectIdAndParentIdIsNullOrderByNameAsc(subjectId)
        : folders.findBySubjectIdAndParentIdOrderByNameAsc(subjectId, current.getId());
    List<Material> files = current == null
        ? materials.findBySubjectIdAndFolderIdIsNullOrderByCreatedAtDesc(subjectId)
        : materials.findBySubjectIdAndFolderIdOrderByCreatedAtDesc(subjectId, current.getId());
    return new LibraryResponse(
        subjectId,
        folderId,
        title(current, subject),
        location(current, subject),
        false,
        breadcrumbs(current),
        children.stream().map(FolderService::toResponse).toList(),
        files.stream().map(MaterialService::toResponse).toList());
  }

  @Transactional
  public FolderResponse create(AuthenticatedUser user, UUID subjectId, String rawName, UUID parentId) {
    Subject subject = courses.requireSubject(subjectId);
    access.requireManager(user, subject.getCourseId());
    String name = cleanName(rawName);
    ContentFolder parent = parentId == null ? null : requireInSubject(parentId, subjectId);
    boolean taken = parent == null
        ? folders.findBySubjectIdAndParentIdIsNullAndNameIgnoreCase(subjectId, name).isPresent()
        : folders.findBySubjectIdAndParentIdAndNameIgnoreCase(subjectId, parent.getId(), name).isPresent();
    if (taken) {
      throw new ApiException(HttpStatus.CONFLICT, "A folder with that name is already here");
    }
    ContentFolder folder = new ContentFolder();
    folder.setCourseId(subject.getCourseId());
    folder.setSubjectId(subjectId);
    folder.setParentId(parent == null ? null : parent.getId());
    folder.setName(name);
    folder.setCreatedBy(user.id());
    String prefix = prefix(folder, subject);
    StoredObject stored = storage.putFolder(prefix);
    folder.setS3Prefix(stored.objectKey());
    folder.setBucket(stored.bucket());
    folder.setS3Location(stored.s3Location());
    return toResponse(folders.save(folder));
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    ContentFolder folder = folders.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Folder not found"));
    access.requireManager(user, folder.getCourseId());
    if (folders.existsByParentId(id) || materials.existsByFolderId(id)) {
      throw new ApiException(HttpStatus.CONFLICT, "Move or remove the files in this folder first");
    }
    folders.delete(folder);
  }

  public ContentFolder requireInSubject(UUID folderId, UUID subjectId) {
    ContentFolder folder = folders.findById(folderId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Folder not found"));
    if (!folder.getSubjectId().equals(subjectId)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That folder is not in this subject");
    }
    return folder;
  }

  private List<FolderResponse> breadcrumbs(ContentFolder current) {
    List<FolderResponse> path = new ArrayList<>();
    ContentFolder cursor = current;
    int guard = 0;
    while (cursor != null && guard++ < 20) {
      path.add(0, toResponse(cursor));
      cursor = cursor.getParentId() == null ? null : folders.findById(cursor.getParentId()).orElse(null);
    }
    return path;
  }

  private String prefix(ContentFolder start, Subject subject) {
    List<String> names = new ArrayList<>();
    ContentFolder cursor = start;
    int guard = 0;
    while (cursor != null && guard++ < 20) {
      names.add(0, cursor.getName().replace(' ', '-'));
      UUID parentId = cursor.getParentId();
      cursor = parentId == null ? null : folders.findById(parentId).orElse(null);
    }
    return "courses/" + subject.getCourseId() + "/subjects/" + subject.getId() + "/" + String.join("/", names) + "/";
  }

  private static String title(ContentFolder current, Subject subject) {
    return current == null ? subject.getTitle() : current.getName();
  }

  private String location(ContentFolder current, Subject subject) {
    if (current != null) {
      return current.getS3Location();
    }
    return storage.location("courses/" + subject.getCourseId() + "/subjects/" + subject.getId() + "/");
  }

  static String cleanName(String raw) {
    String name = raw == null ? "" : raw.trim().replaceAll("\\s+", " ");
    if (name.isEmpty() || name.length() > 80 || name.contains("..") || name.indexOf('/') >= 0 || name.indexOf('\\') >= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a folder name with letters, numbers, spaces, or hyphens");
    }
    if (!name.matches("[A-Za-z0-9][A-Za-z0-9 ._-]*")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a folder name with letters, numbers, spaces, or hyphens");
    }
    return name;
  }

  static FolderResponse toResponse(ContentFolder folder) {
    return new FolderResponse(folder.getId(), folder.getParentId(), folder.getName(), folder.getBucket(), folder.getS3Location(), folder.getCreatedAt());
  }
}
