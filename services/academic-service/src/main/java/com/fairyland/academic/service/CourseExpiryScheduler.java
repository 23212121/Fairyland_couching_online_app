package com.fairyland.academic.service;

import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.events.DomainEvents;
import com.fairyland.common.events.DomainEvents.CourseExpiryReminderEvent;
import com.fairyland.common.messaging.EventPublisher;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
public class CourseExpiryScheduler {
  private static final Logger log = LoggerFactory.getLogger(CourseExpiryScheduler.class);
  private static final List<Integer> NOTICE_DAYS = List.of(15, 7, 1);

  private final EnrollmentRepository enrollments;
  private final CourseRepository courses;
  private final IdentityClient identity;
  private final EventPublisher events;

  public CourseExpiryScheduler(
      EnrollmentRepository enrollments,
      CourseRepository courses,
      IdentityClient identity,
      EventPublisher events) {
    this.enrollments = enrollments;
    this.courses = courses;
    this.identity = identity;
    this.events = events;
  }

  @Scheduled(fixedDelay = 3600000)
  @Transactional
  public void expireAndNotify() {
    Instant now = Instant.now();
    for (Enrollment enrollment : enrollments.findByStatus("ACTIVE")) {
      Instant expiry = enrollment.getExpiresAt();
      if (expiry == null) {
        continue;
      }
      if (!expiry.isAfter(now)) {
        enrollment.setStatus("EXPIRED");
        enrollments.save(enrollment);
        continue;
      }
      long days = Duration.between(now, expiry).toDays();
      Integer notice = NOTICE_DAYS.stream().filter(item -> item == days).findFirst().orElse(null);
      if (notice == null || notice.equals(enrollment.getLastExpiryNoticeDays())) {
        continue;
      }
      Course course = courses.findById(enrollment.getCourseId()).orElse(null);
      if (course == null) {
        continue;
      }
      try {
        UserInfo student = identity.user(enrollment.getStudentId());
        events.publish(DomainEvents.COURSE_EXPIRY_REMINDER, new CourseExpiryReminderEvent(
            enrollment.getId(),
            student.id(),
            student.email(),
            course.getTitle(),
            days));
        enrollment.setLastExpiryNoticeDays(notice);
        enrollments.save(enrollment);
      } catch (RuntimeException ex) {
        log.warn("Could not send expiry notice for enrollment {}: {}", enrollment.getId(), ex.getMessage());
      }
    }
  }
}
