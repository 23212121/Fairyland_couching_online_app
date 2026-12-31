package com.fairyland.common.events;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class DomainEvents {
  private DomainEvents() {}

  public static final String PAYMENT_CAPTURED = "payment.captured";
  public static final String ANNOUNCEMENT_PUBLISHED = "announcement.published";
  public static final String CLASS_SCHEDULED = "class.scheduled";
  public static final String CLASS_REMINDER = "class.reminder";
  public static final String CLASS_STARTED = "class.started";
  public static final String CLASS_CANCELLED = "class.cancelled";
  public static final String QUIZ_PUBLISHED = "quiz.published";
  public static final String USER_CREATED = "user.created";
  public static final String VIDEO_PUBLISHED = "video.published";
  public static final String COURSE_EXPIRY_REMINDER = "course.expiry.reminder";

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record PaymentCapturedEvent(
      UUID paymentId,
      UUID courseId,
      UUID studentId,
      String studentEmail,
      String studentName,
      String courseTitle,
      BigDecimal amountInr) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record AnnouncementPublishedEvent(
      UUID announcementId,
      String title,
      String body,
      List<UUID> recipientIds) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record ClassNoticeEvent(
      UUID classId,
      UUID courseId,
      String courseTitle,
      String title,
      Instant startAt,
      List<UUID> recipientIds,
      Instant endAt,
      String teacherName,
      String chapterTitle,
      String subjectTitle) {
    public ClassNoticeEvent(
        UUID classId,
        UUID courseId,
        String courseTitle,
        String title,
        Instant startAt,
        List<UUID> recipientIds) {
      this(classId, courseId, courseTitle, title, startAt, recipientIds, null, null, null, null);
    }
  }

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record QuizPublishedEvent(
      UUID quizId,
      String title,
      UUID courseId,
      List<UUID> recipientIds) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record UserCreatedEvent(
      UUID userId,
      String email,
      String fullName,
      String role) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record VideoPublishedEvent(
      UUID videoId,
      String title,
      String subjectName,
      String className,
      List<UUID> recipientIds) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  public record CourseExpiryReminderEvent(
      UUID enrollmentId,
      UUID studentId,
      String studentEmail,
      String courseTitle,
      long daysLeft) {}
}
