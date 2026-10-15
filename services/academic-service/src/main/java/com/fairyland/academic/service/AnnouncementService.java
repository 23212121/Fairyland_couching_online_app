package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.events.DomainEvents.AnnouncementPublishedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.academic.domain.Announcement;
import com.fairyland.academic.domain.Audience;
import com.fairyland.academic.domain.Subject;
import com.fairyland.academic.dto.AcademicDtos.AnnouncementResponse;
import com.fairyland.academic.dto.AcademicDtos.CreateAnnouncementRequest;
import com.fairyland.academic.repo.AnnouncementRepository;
import com.fairyland.academic.repo.CourseTeacherRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AnnouncementService {
  private final AnnouncementRepository announcements;
  private final CourseService courses;
  private final AccessService access;
  private final EnrollmentRepository enrollments;
  private final CourseTeacherRepository teachers;
  private final IdentityClient identity;
  private final EventPublisher events;

  @Autowired
  public AnnouncementService(
      AnnouncementRepository announcements,
      CourseService courses,
      AccessService access,
      EnrollmentRepository enrollments,
      CourseTeacherRepository teachers,
      IdentityClient identity,
      EventPublisher events) {
    this.announcements = announcements;
    this.courses = courses;
    this.access = access;
    this.enrollments = enrollments;
    this.teachers = teachers;
    this.identity = identity;
    this.events = events;
  }

  public List<AnnouncementResponse> list(AuthenticatedUser user) {
    return announcements.findTop200ByOrderByCreatedAtDesc().stream()
        .filter(item -> visible(user, item))
        .map(AnnouncementService::toResponse)
        .toList();
  }

  @Transactional
  public AnnouncementResponse create(AuthenticatedUser user, CreateAnnouncementRequest request) {
    UUID courseId = request.courseId();
    UUID subjectId = request.subjectId();
    if (request.audience() == Audience.ALL) {
      AccessGuard.requireAdmin(user);
      courseId = null;
      subjectId = null;
    } else if (request.audience() == Audience.COURSE) {
      if (courseId == null) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course");
      }
      access.requireCourse(courseId);
      access.requireManager(user, courseId);
      subjectId = null;
    } else {
      if (subjectId == null) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a subject");
      }
      Subject subject = courses.requireSubject(subjectId);
      courseId = subject.getCourseId();
      access.requireManager(user, courseId);
    }
    Announcement announcement = new Announcement();
    announcement.setTitle(request.title().trim());
    announcement.setBody(request.body().trim());
    announcement.setAudience(request.audience());
    announcement.setCourseId(courseId);
    announcement.setSubjectId(subjectId);
    announcement.setCreatedBy(user.id());
    announcement.setCreatedByName(user.fullName() == null ? "Fairyland" : user.fullName());
    announcements.save(announcement);
    List<UUID> recipients = recipients(announcement);
    events.publish("announcement.published", new AnnouncementPublishedEvent(
        announcement.getId(), announcement.getTitle(), announcement.getBody(), recipients));
    return toResponse(announcement);
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    Announcement announcement = announcements.findById(id)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Announcement not found"));
    if (!user.role().isAdmin() && !announcement.getCreatedBy().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot delete this announcement");
    }
    announcements.delete(announcement);
  }

  private List<UUID> recipients(Announcement announcement) {
    if (announcement.getAudience() == Audience.ALL) {
      return identity.byRole(Role.STUDENT).stream().map(user -> user.id()).toList();
    }
    return courses.recipientIds(announcement.getCourseId()).stream()
        .filter(id -> enrollments.existsByCourseIdAndStudentId(announcement.getCourseId(), id))
        .toList();
  }

  private boolean visible(AuthenticatedUser user, Announcement announcement) {
    if (user.role().isAdmin()) {
      return true;
    }
    if (announcement.getAudience() == Audience.ALL) {
      return true;
    }
    UUID courseId = announcement.getCourseId();
    if (courseId == null) {
      return false;
    }
    if (user.role() == Role.TEACHER) {
      return teachers.existsByCourseIdAndTeacherId(courseId, user.id());
    }
    return enrollments.existsByCourseIdAndStudentId(courseId, user.id());
  }

  private static AnnouncementResponse toResponse(Announcement announcement) {
    return new AnnouncementResponse(
        announcement.getId(),
        announcement.getTitle(),
        announcement.getBody(),
        announcement.getAudience(),
        announcement.getCourseId(),
        announcement.getSubjectId(),
        announcement.getCreatedBy(),
        announcement.getCreatedByName(),
        announcement.getCreatedAt());
  }
}
