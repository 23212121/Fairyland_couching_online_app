package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.events.DomainEvents.AnnouncementPublishedEvent;
import com.fairyland.common.events.DomainEvents.ClassNoticeEvent;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fairyland.common.events.DomainEvents.QuizPublishedEvent;
import com.fairyland.common.events.DomainEvents.UserCreatedEvent;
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
        "You paid INR " + event.amountInr() + " for " + event.courseTitle() + ". The course opens between its start and end time.");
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
    notices.notifyMany(event.recipientIds(), "CLASS", event.classId().toString(), "Class scheduled", event.courseTitle() + ": " + event.title() + " starts " + WHEN.format(event.startAt()) + ".");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.class.reminder", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "class.reminder"))
  public void classReminder(String payload) throws Exception {
    ClassNoticeEvent event = objectMapper.readValue(payload, ClassNoticeEvent.class);
    notices.notifyMany(event.recipientIds(), "CLASS_REMINDER", event.classId().toString(), "Class starting soon", event.courseTitle() + ": " + event.title() + " starts " + WHEN.format(event.startAt()) + ".");
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "communication.quiz.published", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "quiz.published"))
  public void quiz(String payload) throws Exception {
    QuizPublishedEvent event = objectMapper.readValue(payload, QuizPublishedEvent.class);
    notices.notifyMany(event.recipientIds(), "QUIZ", event.quizId().toString(), "New quiz", event.title() + " is ready.");
  }
}
