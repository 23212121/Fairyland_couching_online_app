package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.Enrollment;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.EnrollmentRepository;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fasterxml.jackson.databind.ObjectMapper;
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
  private final ObjectMapper objectMapper;

  @Autowired
  public EnrollmentListener(EnrollmentRepository enrollments, CourseRepository courses, ObjectMapper objectMapper) {
    this.enrollments = enrollments;
    this.courses = courses;
    this.objectMapper = objectMapper;
  }

  @RabbitListener(bindings = @QueueBinding(
      value = @Queue(name = "academic.payment.captured", durable = "true"),
      exchange = @Exchange(name = "fairyland.events", type = ExchangeTypes.TOPIC),
      key = "payment.captured"))
  @Transactional
  public void onPayment(String payload) throws Exception {
    PaymentCapturedEvent event = objectMapper.readValue(payload, PaymentCapturedEvent.class);
    if (enrollments.existsByPaymentId(event.paymentId()) || enrollments.existsByCourseIdAndStudentId(event.courseId(), event.studentId())) {
      return;
    }
    if (!courses.existsById(event.courseId())) {
      log.error("Payment {} captured for missing course {}", event.paymentId(), event.courseId());
      return;
    }
    Enrollment enrollment = new Enrollment();
    enrollment.setCourseId(event.courseId());
    enrollment.setStudentId(event.studentId());
    enrollment.setPaymentId(event.paymentId());
    try {
      enrollments.saveAndFlush(enrollment);
    } catch (DataIntegrityViolationException ex) {
      log.info("Enrollment already exists for payment {}", event.paymentId());
    }
  }
}
