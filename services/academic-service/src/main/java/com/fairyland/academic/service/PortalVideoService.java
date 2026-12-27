package com.fairyland.academic.service;

import com.fairyland.academic.domain.MenuFile;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.SectionSubjectTeacher;
import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.AcademicDtos.PortalUploadMenuResponse;
import com.fairyland.academic.dto.AcademicDtos.PortalVideoResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoGroupResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoLinkResponse;
import com.fairyland.academic.dto.CatalogDtos.PortalLessonRow;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.SectionSubjectTeacherRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.events.DomainEvents;
import com.fairyland.common.events.DomainEvents.VideoPublishedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class PortalVideoService {
  private static final Logger log = LoggerFactory.getLogger(PortalVideoService.class);

  private final MenuService menus;
  private final MaterialService materials;
  private final ClassCatalogService catalog;
  private final CatalogService catalogCourses;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SectionEnrollmentRepository enrollments;
  private final SectionSubjectTeacherRepository sectionSubjectTeachers;
  private final EventPublisher events;

  public PortalVideoService(
      MenuService menus,
      MaterialService materials,
      ClassCatalogService catalog,
      CatalogService catalogCourses,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SectionEnrollmentRepository enrollments,
      SectionSubjectTeacherRepository sectionSubjectTeachers,
      EventPublisher events) {
    this.menus = menus;
    this.materials = materials;
    this.catalog = catalog;
    this.catalogCourses = catalogCourses;
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.enrollments = enrollments;
    this.sectionSubjectTeachers = sectionSubjectTeachers;
    this.events = events;
  }

  public PortalUploadMenuResponse uploadMenu(AuthenticatedUser user) {
    UUID menuId = menus.ensurePortalVideoMenu(user);
    return new PortalUploadMenuResponse(menuId, MenuService.PORTAL_VIDEO_MENU_NAME);
  }

  public List<PortalVideoResponse> list(AuthenticatedUser user) {
    AccessGuard.requireCoachingAccess(user);
    Audience audience = audienceFor(user);
    List<PortalVideoResponse> rows = new ArrayList<>();
    for (MenuFile file : menus.videoFiles()) {
      MenuFileResponse view = toFileView(file);
      PortalVideoResponse row = fromMenu(view);
      if (visible(user, audience, row, file.getDescription(), file.getUploadedBy())) {
        rows.add(row);
      }
    }
    for (VideoGroupResponse group : materials.links(user)) {
      String place = group.courseTitle() + " · " + group.subjectTitle() + " · " + group.folderName();
      for (VideoLinkResponse video : group.videos()) {
        rows.add(
            new PortalVideoResponse(
                "COURSE",
                video.id(),
                video.name(),
                place,
                video.name(),
                video.contentType(),
                video.sizeBytes(),
                null,
                group.courseTitle(),
                group.folderName(),
                group.subjectTitle(),
                "all_students",
                "published",
                false,
                true));
      }
    }
    for (PortalLessonRow lesson : catalogCourses.portalLessons(user)) {
      String place = lesson.courseTitle() + " · " + lesson.chapterTitle();
      rows.add(
          new PortalVideoResponse(
              "CATALOG",
              lesson.id(),
              lesson.title(),
              place,
              lesson.fileName(),
              lesson.contentType(),
              0,
              lesson.createdAt(),
              lesson.className(),
              lesson.sectionName(),
              lesson.subjectTitle(),
              "all_students",
              lesson.status(),
              lesson.preview(),
              lesson.entitled()));
    }
    rows.sort(
        Comparator.comparing(PortalVideoResponse::subjectName, Comparator.nullsLast(String.CASE_INSENSITIVE_ORDER))
            .thenComparing(PortalVideoResponse::createdAt, Comparator.nullsLast(Comparator.reverseOrder()))
            .thenComparing(PortalVideoResponse::title, String.CASE_INSENSITIVE_ORDER));
    return rows;
  }

  public void requireWatch(AuthenticatedUser user, MenuFile file) {
    if (file == null || !"VIDEO".equalsIgnoreCase(file.getKind())) {
      return;
    }
    PortalVideoResponse row = fromMenu(toFileView(file));
    if (!visible(user, audienceFor(user), row, file.getDescription(), file.getUploadedBy())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This video is for students assigned to that subject");
    }
  }

  public void notifyMenuVideo(AuthenticatedUser user, MenuFileResponse file) {
    if (file == null || !"VIDEO".equalsIgnoreCase(file.kind())) {
      return;
    }
    VideoMeta meta = VideoMeta.parse(file.menuPath(), file.description());
    if (meta.draft() || !meta.notifyAssigned()) {
      return;
    }
    if (meta.publishAt() != null && meta.publishAt().isAfter(Instant.now())) {
      return;
    }
    List<UUID> recipients = recipientsFor(meta, user.id());
    if (recipients.isEmpty()) {
      return;
    }
    try {
      events.publish(
          DomainEvents.VIDEO_PUBLISHED,
          new VideoPublishedEvent(file.id(), file.title(), meta.subjectName(), meta.className(), recipients));
    } catch (Exception ex) {
      log.warn("Could not notify students about video {}", file.id(), ex);
    }
  }

  public void notifyCourseVideo(AuthenticatedUser user, UUID videoId, String title, String subjectTitle, String courseTitle, List<UUID> recipientIds) {
    if (recipientIds == null || recipientIds.isEmpty()) {
      return;
    }
    List<UUID> recipients = new ArrayList<>(new LinkedHashSet<>(recipientIds));
    recipients.remove(user.id());
    if (recipients.isEmpty()) {
      return;
    }
    try {
      events.publish(
          DomainEvents.VIDEO_PUBLISHED,
          new VideoPublishedEvent(videoId, title, subjectTitle, courseTitle, recipients));
    } catch (Exception ex) {
      log.warn("Could not notify students about course video {}", videoId, ex);
    }
  }

  private PortalVideoResponse fromMenu(MenuFileResponse file) {
    VideoMeta meta = VideoMeta.parse(file.menuPath(), file.description());
    String subject = blankTo(meta.subjectName(), lastPath(file.menuPath()));
    String subtitle = file.menuPath() == null || file.menuPath().isBlank() ? subject : file.menuPath();
    return new PortalVideoResponse(
        "MENU",
        file.id(),
        file.title(),
        subtitle,
        file.fileName(),
        file.contentType(),
        file.sizeBytes(),
        file.createdAt(),
        meta.className(),
        meta.sectionName(),
        subject,
        meta.visibility(),
        meta.draft() ? "draft" : "published",
        false,
        true);
  }

  private boolean visible(
      AuthenticatedUser user, Audience audience, PortalVideoResponse row, String description, UUID uploadedBy) {
    VideoMeta meta = VideoMeta.parse(row.subtitle(), description);
    if (user.role().isAdmin()) {
      return true;
    }
    if (user.role() == Role.TEACHER && uploadedBy != null && uploadedBy.equals(user.id())) {
      return true;
    }
    if (meta.draft()) {
      return user.role() == Role.TEACHER;
    }
    if (meta.publishAt() != null && meta.publishAt().isAfter(Instant.now()) && user.role() != Role.TEACHER) {
      return false;
    }
    if (user.role() == Role.TEACHER) {
      if (audience.allAccess()) {
        return true;
      }
      if (audience.classNames().isEmpty() && audience.subjectNames().isEmpty()) {
        return false;
      }
      return matchesAudience(audience, row, meta);
    }
    if (user.role() == Role.STUDENT) {
      if (audience.subjectNames().isEmpty() && audience.classNames().isEmpty()) {
        return false;
      }
      String subject = blankTo(row.subjectName(), meta.subjectName());
      if (subject == null || subject.isBlank()) {
        return false;
      }
      return matchesAudience(audience, row, meta);
    }
    return false;
  }

  private boolean matchesAudience(Audience audience, PortalVideoResponse row, VideoMeta meta) {
    String subject = blankTo(row.subjectName(), meta.subjectName());
    String className = blankTo(row.className(), meta.className());
    String section = blankTo(row.sectionName(), meta.sectionName());
    if (subject != null && !subject.isBlank() && !audience.subjectNames().isEmpty() && !namesMatchAny(subject, audience.subjectNames())) {
      return false;
    }
    if (className != null && !className.isBlank() && !audience.classNames().isEmpty() && !namesMatchAny(className, audience.classNames())) {
      return false;
    }
    if (meta.sectionOnly()) {
      return section != null && namesMatchAny(section, audience.sectionNames());
    }
    return true;
  }

  private Audience audienceFor(AuthenticatedUser user) {
    if (user.role().isAdmin()) {
      return Audience.all();
    }
    if (user.role() == Role.TEACHER) {
      ClassCatalogService.TeacherAssignmentScope scope = catalog.assignmentScope(user);
      if (scope.fullAccess()) {
        return Audience.all();
      }
      return audienceFromIds(scope.classIds(), scope.sectionIds(), scope.subjectIds());
    }
    Set<UUID> classIds = new HashSet<>();
    Set<UUID> sectionIds = new HashSet<>();
    Set<UUID> subjectIds = new HashSet<>();
    for (SectionEnrollment enrollment : enrollments.findByStudentUserIdAndStatus(user.id(), "ACTIVE")) {
      sectionIds.add(enrollment.getSectionId());
      sections.findById(enrollment.getSectionId()).ifPresent(section -> {
        classIds.add(section.getClassId());
        for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(section.getClassId())) {
          subjectIds.add(subject.getId());
        }
      });
    }
    return audienceFromIds(classIds, sectionIds, subjectIds);
  }

  private Audience audienceFromIds(Set<UUID> classIds, Set<UUID> sectionIds, Set<UUID> subjectIds) {
    Set<String> classNames = new HashSet<>();
    Set<String> sectionNames = new HashSet<>();
    Set<String> subjectNames = new HashSet<>();
    if (classIds != null) {
      for (SchoolGradeClass grade : classes.findAllById(classIds)) {
        classNames.add(grade.getName());
        classNames.add(grade.getCode());
      }
    }
    if (sectionIds != null) {
      for (SchoolGradeSection section : sections.findAllById(sectionIds)) {
        sectionNames.add(section.getName());
      }
    }
    if (subjectIds != null) {
      for (SchoolGradeSubject subject : subjects.findAllById(subjectIds)) {
        subjectNames.add(subject.getSubjectName());
      }
    }
    return new Audience(false, classNames, sectionNames, subjectNames);
  }

  private List<UUID> recipientsFor(VideoMeta meta, UUID uploaderId) {
    Set<UUID> ids = new LinkedHashSet<>();
    if (meta.catalogSectionId() != null) {
      UUID sectionId = meta.catalogSectionId();
      sections.findById(sectionId).ifPresent(section -> {
        enrollments.findBySectionIdAndStatus(sectionId, "ACTIVE").forEach(row -> ids.add(row.getStudentUserId()));
        if (meta.notifyTeachers() && section.getClassTeacherId() != null) {
          ids.add(section.getClassTeacherId());
        }
      });
      if (meta.catalogSubjectId() != null) {
        UUID subjectId = meta.catalogSubjectId();
        subjects.findById(subjectId).ifPresent(subject -> {
          if (meta.notifyTeachers() && subject.getDefaultTeacherId() != null) {
            ids.add(subject.getDefaultTeacherId());
          }
        });
        if (meta.notifyTeachers()) {
          for (SectionSubjectTeacher link : sectionSubjectTeachers.findBySectionId(sectionId)) {
            if (subjectId.equals(link.getSubjectId()) && link.getTeacherId() != null) {
              ids.add(link.getTeacherId());
            }
          }
        }
      } else if (meta.notifyTeachers()) {
        for (SectionSubjectTeacher link : sectionSubjectTeachers.findBySectionId(sectionId)) {
          if (link.getTeacherId() != null) {
            ids.add(link.getTeacherId());
          }
        }
      }
      ids.remove(uploaderId);
      return new ArrayList<>(ids);
    }
    List<SchoolGradeClass> matchedClasses = new ArrayList<>();
    for (SchoolGradeClass grade : classes.findAll()) {
      if (meta.className() == null || meta.className().isBlank() || namesMatch(grade.getName(), meta.className()) || namesMatch(grade.getCode(), meta.className())) {
        boolean subjectHit = meta.subjectName() == null || meta.subjectName().isBlank();
        for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(grade.getId())) {
          if (meta.subjectName() == null || meta.subjectName().isBlank() || namesMatch(subject.getSubjectName(), meta.subjectName())) {
            subjectHit = true;
            break;
          }
        }
        if (subjectHit) {
          matchedClasses.add(grade);
        }
      }
    }
    for (SchoolGradeClass grade : matchedClasses) {
      for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(grade.getId())) {
        if (meta.sectionOnly() && !namesMatch(section.getName(), meta.sectionName())) {
          continue;
        }
        enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE").forEach(row -> ids.add(row.getStudentUserId()));
        if (meta.notifyTeachers() && section.getClassTeacherId() != null) {
          ids.add(section.getClassTeacherId());
        }
      }
      for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(grade.getId())) {
        if (meta.subjectName() != null && !meta.subjectName().isBlank() && !namesMatch(subject.getSubjectName(), meta.subjectName())) {
          continue;
        }
        if (meta.notifyTeachers() && subject.getDefaultTeacherId() != null) {
          ids.add(subject.getDefaultTeacherId());
        }
      }
    }
    ids.remove(uploaderId);
    return new ArrayList<>(ids);
  }

  private static MenuFileResponse toFileView(MenuFile file) {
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

  private static String lastPath(String path) {
    if (path == null || path.isBlank()) {
      return "Videos";
    }
    String[] parts = path.split("\\s*/\\s*");
    return parts[parts.length - 1];
  }

  private static String blankTo(String value, String fallback) {
    return value == null || value.isBlank() ? fallback : value;
  }

  private static boolean namesMatchAny(String value, Set<String> names) {
    for (String name : names) {
      if (namesMatch(value, name)) {
        return true;
      }
    }
    return false;
  }

  static boolean namesMatch(String left, String right) {
    String a = norm(left);
    String b = norm(right);
    if (a.isEmpty() || b.isEmpty()) {
      return false;
    }
    return a.equals(b) || a.contains(b) || b.contains(a);
  }

  static String norm(String raw) {
    if (raw == null) {
      return "";
    }
    String value = raw.trim().toLowerCase(Locale.ROOT).replaceAll("\\s+", " ");
    if (value.startsWith("class ")) {
      value = value.substring(6).trim();
    }
    return value;
  }

  private record Audience(boolean allAccess, Set<String> classNames, Set<String> sectionNames, Set<String> subjectNames) {
    static Audience all() {
      return new Audience(true, Set.of(), Set.of(), Set.of());
    }
  }

  record VideoMeta(
      String className,
      String sectionName,
      String subjectName,
      String visibility,
      boolean draft,
      boolean notifyAssigned,
      boolean notifyTeachers,
      UUID catalogSectionId,
      UUID catalogSubjectId,
      Instant publishAt) {
    boolean sectionOnly() {
      return "section_only".equalsIgnoreCase(visibility) || "section".equalsIgnoreCase(visibility);
    }

    static VideoMeta parse(String path, String description) {
      String className = null;
      String sectionName = null;
      String subjectName = null;
      if (path != null && !path.isBlank()) {
        String[] parts = path.split("\\s*/\\s*");
        if (parts.length >= 3) {
          className = parts[0].trim();
          sectionName = parts[1].trim();
          subjectName = parts[2].trim();
        } else if (parts.length == 2) {
          className = parts[0].trim();
          subjectName = parts[1].trim();
        } else if (parts.length == 1 && !parts[0].equalsIgnoreCase(MenuService.PORTAL_VIDEO_MENU_NAME)) {
          subjectName = parts[0].trim();
        }
      }
      String visibility = "all_students";
      boolean draft = false;
      boolean notify = true;
      boolean notifyTeachers = true;
      UUID catalogSectionId = null;
      UUID catalogSubjectId = null;
      Instant publishAt = null;
      if (description != null && !description.isBlank()) {
        for (String line : description.split("\\R")) {
          String text = line.trim();
          int colon = text.indexOf(':');
          if (colon <= 0) {
            continue;
          }
          String key = text.substring(0, colon).trim();
          String value = text.substring(colon + 1).trim();
          if (key.equalsIgnoreCase("Visibility")) {
            visibility = value.toLowerCase(Locale.ROOT);
          } else if (key.equalsIgnoreCase("Status")) {
            draft = value.equalsIgnoreCase("draft");
          } else if (key.equalsIgnoreCase("Section") && (sectionName == null || sectionName.isBlank())) {
            sectionName = value;
          } else if (key.equalsIgnoreCase("Notify")) {
            notify = !(value.equalsIgnoreCase("none") || value.equalsIgnoreCase("no") || value.equalsIgnoreCase("off"));
          } else if (key.equalsIgnoreCase("NotifyTeachers")) {
            notifyTeachers = !(value.equalsIgnoreCase("no") || value.equalsIgnoreCase("off") || value.equalsIgnoreCase("false"));
          } else if (key.equalsIgnoreCase("SectionId") && !value.isBlank()) {
            try {
              catalogSectionId = UUID.fromString(value);
            } catch (Exception ignored) {
              // skip invalid id
            }
          } else if (key.equalsIgnoreCase("CatalogSubjectId") && !value.isBlank()) {
            try {
              catalogSubjectId = UUID.fromString(value);
            } catch (Exception ignored) {
              // skip invalid id
            }
          } else if (key.equalsIgnoreCase("PublishAt") && !value.isBlank()) {
            try {
              publishAt = Instant.parse(value);
            } catch (Exception ignored) {
              // keep immediate publish
            }
          }
        }
      }
      return new VideoMeta(
          className,
          sectionName,
          subjectName,
          visibility,
          draft,
          notify,
          notifyTeachers,
          catalogSectionId,
          catalogSubjectId,
          publishAt);
    }
  }
}
