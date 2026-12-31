package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.events.DomainEvents.AnnouncementPublishedEvent;
import com.fairyland.common.events.DomainEvents.ClassNoticeEvent;
import com.fairyland.common.events.DomainEvents.CourseExpiryReminderEvent;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fairyland.common.events.DomainEvents.QuizPublishedEvent;
import com.fairyland.common.events.DomainEvents.UserCreatedEvent;
import com.fairyland.common.events.DomainEvents.VideoPublishedEvent;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

@Component
public class EventListeners {
  private static final DateTimeFormatter WHEN = DateTimeFormatter.ofPattern("d MMM yyyy, h:mm a").withZone(ZoneId.of("Asia/Kolkata"));
  private final ObjectMapper objectMapper;
  private final NoticeService notices;

  @Autowired
  public EventListeners(ObjectMapper objectMapper, NoticeService notices) {
    this.objectMapper = objectMapper;
    this.notices = notices;
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.user.created", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "user.created"))
  public void userCreated(String payload) throws Exception {
    UserCreatedEvent event = objectMapper.readValue(payload, UserCreatedEvent.class);
    notices.notifyUser(
        event.userId(),
        event.email(),
        "WELCOME",
        event.userId().toString(),
        "Welcome to Fairyland",
        "Hello " + event.fullName() + ", your " + event.role().toLowerCase().replace('_', ' ') + " account is ready. Sign in with the password shared by your institute.");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.payment.captured", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "payment.captured"))
  public void payment(String payload) throws Exception {
    PaymentCapturedEvent event = objectMapper.readValue(payload, PaymentCapturedEvent.class);
    notices.notifyUser(
        event.studentId(),
        event.studentEmail(),
        "PAYMENT",
        event.paymentId().toString(),
        "Payment received",
        "You paid INR " + event.amountInr() + " for " + event.courseTitle() + ". That course is now active on your account.");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.course.expiry", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "course.expiry.reminder"))
  public void expiry(String payload) throws Exception {
    CourseExpiryReminderEvent event = objectMapper.readValue(payload, CourseExpiryReminderEvent.class);
    notices.notifyUser(
        event.studentId(),
        event.studentEmail(),
        "COURSE_EXPIRY",
        event.enrollmentId() + "-" + event.daysLeft(),
        event.daysLeft() == 1 ? "Your course expires tomorrow" : "Your course expires in " + event.daysLeft() + " days",
        event.courseTitle() + " access ends in " + event.daysLeft() + " day(s). Renew to keep videos, live classes and materials.");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.announcement", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "announcement.published"))
  public void announcement(String payload) throws Exception {
    AnnouncementPublishedEvent event = objectMapper.readValue(payload, AnnouncementPublishedEvent.class);
    notices.notifyMany(event.recipientIds(), "ANNOUNCEMENT", event.announcementId().toString(), event.title(), event.body());
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.class.scheduled", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "class.scheduled"))
  public void classScheduled(String payload) throws Exception {
    ClassNoticeEvent event = objectMapper.readValue(payload, ClassNoticeEvent.class);
    notices.notifyMany(event.recipientIds(), "CLASS", event.classId().toString(), "Live class scheduled", classBody(event, null));
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.class.reminder", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "class.reminder"))
  public void classReminder(String payload) throws Exception {
    ClassNoticeEvent event = objectMapper.readValue(payload, ClassNoticeEvent.class);
    notices.notifyMany(event.recipientIds(), "CLASS_REMINDER", event.classId().toString(), "Live class starting soon", classBody(event, "Your live class starts soon."));
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.class.started", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "class.started"))
  public void classStarted(String payload) throws Exception {
    ClassNoticeEvent event = objectMapper.readValue(payload, ClassNoticeEvent.class);
    notices.notifyMany(
        event.recipientIds(),
        "CLASS_LIVE",
        event.classId().toString(),
        "Live class started",
        classBody(event, "Your live class is live now. Open Live Classes and tap Join."));
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.class.cancelled", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "class.cancelled"))
  public void classCancelled(String payload) throws Exception {
    ClassNoticeEvent event = objectMapper.readValue(payload, ClassNoticeEvent.class);
    notices.notifyMany(
        event.recipientIds(),
        "CLASS",
        event.classId().toString(),
        "Live class cancelled",
        classBody(event, "This live class was cancelled."));
  }

  private static String classBody(ClassNoticeEvent event, String lead) {
    boolean detailed = event.endAt() != null
        || (event.teacherName() != null && !event.teacherName().isBlank())
        || (event.chapterTitle() != null && !event.chapterTitle().isBlank());
    if (!detailed) {
      String course = event.courseTitle() == null ? "Class" : event.courseTitle();
      String title = event.title() == null ? "Live class" : event.title();
      String start = event.startAt() == null ? "" : " starts " + WHEN.format(event.startAt());
      String prefix = lead == null || lead.isBlank() ? "" : lead + " ";
      return prefix + course + ": " + title + start + ".";
    }
    StringBuilder body = new StringBuilder();
    if (lead != null && !lead.isBlank()) {
      body.append(lead).append('\n');
    }
    appendDetail(body, "Course", event.courseTitle());
    appendDetail(body, "Subject", event.subjectTitle());
    String chapter = event.chapterTitle() == null || event.chapterTitle().isBlank() ? event.title() : event.chapterTitle();
    appendDetail(body, "Chapter", chapter);
    appendDetail(body, "Teacher", event.teacherName());
    if (event.startAt() != null) {
      appendDetail(body, "Starts", WHEN.format(event.startAt()));
    }
    if (event.endAt() != null) {
      appendDetail(body, "Ends", WHEN.format(event.endAt()));
    }
    return body.toString().trim();
  }

  private static void appendDetail(StringBuilder body, String label, String value) {
    if (value == null || value.isBlank()) {
      return;
    }
    body.append(label).append(": ").append(value.trim()).append('\n');
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.quiz.published", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "quiz.published"))
  public void quiz(String payload) throws Exception {
    QuizPublishedEvent event = objectMapper.readValue(payload, QuizPublishedEvent.class);
    notices.notifyMany(event.recipientIds(), "QUIZ", event.quizId().toString(), "New quiz", event.title() + " is ready.");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.video.published", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "video.published"))
  public void videoPublished(String payload) throws Exception {
    VideoPublishedEvent event = objectMapper.readValue(payload, VideoPublishedEvent.class);
    String place = event.subjectName() == null || event.subjectName().isBlank() ? "your course" : event.subjectName();
    if (event.className() != null && !event.className().isBlank()) {
      place = event.className() + " · " + place;
    }
    notices.notifyMany(
        event.recipientIds(),
        "VIDEO",
        event.videoId().toString(),
        "New video: " + event.title(),
        "A new video is available for " + place + ". Open Videos to watch.");
  }
}
