package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
public class EnrollmentListener {
  private static final Logger log = LoggerFactory.getLogger(EnrollmentListener.class);
  private final EnrollmentRepository enrollments;
  private final CourseRepository courses;
  private final ClassCatalogService classCatalog;
  private final ObjectMapper objectMapper;

  @Autowired
  public EnrollmentListener(
      EnrollmentRepository enrollments,
      CourseRepository courses,
      ClassCatalogService classCatalog,
      ObjectMapper objectMapper) {
    this.enrollments = enrollments;
    this.courses = courses;
    this.classCatalog = classCatalog;
    this.objectMapper = objectMapper;
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "academic.payment.captured", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "payment.captured"))
  @Transactional
  public void onPayment(String payload) throws Exception {
    PaymentCapturedEvent event = objectMapper.readValue(payload, PaymentCapturedEvent.class);
    if (enrollments.existsByPaymentId(event.paymentId())) {
      return;
    }
    Course course = courses.findById(event.courseId()).orElse(null);
    if (course == null) {
      log.error("Payment {} captured for missing course {}", event.paymentId(), event.courseId());
      return;
    }
    Instant expiresAt = expiry(course);
    var existing = enrollments.findByCourseIdAndStudentId(event.courseId(), event.studentId());
    Instant activatedAt = Instant.now();
    if (existing.isPresent()) {
      Enrollment enrollment = existing.get();
      enrollment.setPaymentId(event.paymentId());
      enrollment.setExpiresAt(expiresAt);
      enrollment.setStatus("ACTIVE");
      enrollment.setActivatedAt(activatedAt);
      enrollments.save(enrollment);
      if (course.getCatalogSectionId() != null) {
        try {
          classCatalog.enrollStudentAfterOnlinePurchase(course.getCatalogSectionId(), event.studentId());
        } catch (RuntimeException ex) {
          log.warn("Could not auto-enroll student {} into batch {} after payment: {}",
              event.studentId(), course.getCatalogSectionId(), ex.getMessage());
        }
      }
      return;
    }
    Enrollment enrollment = new Enrollment();
    enrollment.setCourseId(event.courseId());
    enrollment.setStudentId(event.studentId());
    enrollment.setPaymentId(event.paymentId());
    enrollment.setExpiresAt(expiresAt);
    enrollment.setStatus("ACTIVE");
    enrollment.setActivatedAt(activatedAt);
    try {
      enrollments.saveAndFlush(enrollment);
    } catch (DataIntegrityViolationException ex) {
      log.info("Enrollment already exists for payment {}", event.paymentId());
    }
    if (course.getCatalogSectionId() != null) {
      try {
        classCatalog.enrollStudentAfterOnlinePurchase(course.getCatalogSectionId(), event.studentId());
      } catch (RuntimeException ex) {
        log.warn("Could not auto-enroll student {} into batch {} after payment: {}",
            event.studentId(), course.getCatalogSectionId(), ex.getMessage());
      }
    }
  }

  static Instant expiry(Course course) {
    Instant now = Instant.now();
    if (course.isLifetime() || course.isFree()) {
      return course.getEndAt();
    }
    if (course.getValidityDays() != null && course.getValidityDays() > 0) {
      return now.plus(course.getValidityDays(), ChronoUnit.DAYS);
    }
    if (course.getValidityMonths() != null && course.getValidityMonths() > 0) {
      return now.plus(course.getValidityMonths() * 30L, ChronoUnit.DAYS);
    }
    return course.getEndAt();
  }
}
