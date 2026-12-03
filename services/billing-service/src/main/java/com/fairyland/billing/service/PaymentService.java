package com.fairyland.billing.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.billing.RazorpaySignatures;
import com.fairyland.billing.domain.Payment;
import com.fairyland.billing.domain.PaymentStatus;
import com.fairyland.billing.repo.PaymentRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.CourseInfo;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

@Service
public class PaymentService {
  private final PaymentRepository payments;
  private final AcademicClient academic;
  private final EventPublisher events;
  private final FairylandProperties properties;
  private final ObjectMapper objectMapper;
  private final RestClient razorpay = RestClient.builder().baseUrl("https://api.razorpay.com").build();

  @Autowired
  public PaymentService(
      PaymentRepository payments,
      AcademicClient academic,
      EventPublisher events,
      FairylandProperties properties,
      ObjectMapper objectMapper) {
    this.payments = payments;
    this.academic = academic;
    this.events = events;
    this.properties = properties;
    this.objectMapper = objectMapper;
  }

  public record OrderResponse(UUID paymentId, String orderId, String keyId, long amountPaise, String currency, String courseTitle) {}

  public record PaymentResponse(
      UUID id,
      UUID courseId,
      String courseTitle,
      UUID studentId,
      BigDecimal amountInr,
      String status,
      String razorpayOrderId,
      String razorpayPaymentId,
      Instant createdAt) {}

  @Transactional
  public OrderResponse createOrder(AuthenticatedUser student, UUID courseId) {
    if (student.role() != com.fairyland.common.Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can buy a course");
    }
    if (!properties.razorpayConfigured()) {
      throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "Add Razorpay test keys before students can pay");
    }
    CourseInfo course = academic.course(courseId);
    if (!course.published()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course is not open for enrollment");
    }
    if (course.free() || course.priceInr() == null || course.priceInr().compareTo(BigDecimal.ZERO) <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course is free. Open it from your subject library.");
    }
    if (Instant.now().isAfter(course.endAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course has ended");
    }
    AccessInfo access = academic.access(courseId, student.id(), student.role());
    if (access.state() == AccessState.ACTIVE || access.state() == AccessState.NOT_STARTED) {
      throw new ApiException(HttpStatus.CONFLICT, "You already bought this course");
    }
    if (access.state() != AccessState.NOT_ENROLLED && access.state() != AccessState.ENDED) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot buy this course");
    }
    long paise = course.priceInr().movePointRight(2).setScale(0, RoundingMode.HALF_UP).longValueExact();
    Payment payment = new Payment();
    payment.setCourseId(course.id());
    payment.setCourseTitle(course.title());
    payment.setStudentId(student.id());
    payment.setStudentEmail(student.email());
    payment.setStudentName(student.fullName() == null ? student.email() : student.fullName());
    payment.setAmountInr(course.priceInr());
    payment.setAmountPaise(paise);
    payment.setStatus(PaymentStatus.PENDING);
    payments.save(payment);
    String orderId = createRazorpayOrder(paise, payment.getId().toString());
    payment.setRazorpayOrderId(orderId);
    payments.save(payment);
    return new OrderResponse(payment.getId(), orderId, properties.getRazorpay().getKeyId(), paise, "INR", course.title());
  }

  @Transactional
  public PaymentResponse verify(AuthenticatedUser student, String orderId, String paymentId, String signature) {
    Payment payment = payments.findByRazorpayOrderId(orderId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Order not found"));
    if (!payment.getStudentId().equals(student.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "That order belongs to another student");
    }
    String payload = orderId + "|" + paymentId;
    if (!RazorpaySignatures.matches(payload, signature, properties.getRazorpay().getKeySecret())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Payment signature did not match");
    }
    return capture(payment, paymentId);
  }

  @Transactional
  public void webhook(String payload, String signature) {
    String secret = properties.getRazorpay().getWebhookSecret();
    if (secret == null || secret.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Set RAZORPAY_WEBHOOK_SECRET before accepting webhooks");
    }
    if (!RazorpaySignatures.matches(payload, signature, secret)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Webhook signature did not match");
    }
    try {
      JsonNode root = objectMapper.readTree(payload);
      String event = root.path("event").asText("");
      if (!"payment.captured".equals(event) && !"order.paid".equals(event)) {
        return;
      }
      JsonNode entity = root.path("payload").path("payment").path("entity");
      String orderId = entity.path("order_id").asText("");
      String paymentId = entity.path("id").asText("");
      if (orderId.isBlank() || paymentId.isBlank()) {
        return;
      }
      payments.findByRazorpayOrderId(orderId).ifPresent(payment -> capture(payment, paymentId));
    } catch (ApiException ex) {
      throw ex;
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Webhook body could not be read");
    }
  }

  public List<PaymentResponse> mine(AuthenticatedUser user) {
    return payments.findByStudentIdOrderByCreatedAtDesc(user.id()).stream().map(PaymentService::toResponse).toList();
  }

  public List<PaymentResponse> all(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return payments.findAllByOrderByCreatedAtDesc().stream().map(PaymentService::toResponse).toList();
  }

  private PaymentResponse capture(Payment payment, String razorpayPaymentId) {
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    payment.setStatus(PaymentStatus.CAPTURED);
    payment.setRazorpayPaymentId(razorpayPaymentId);
    payment.setCapturedAt(Instant.now());
    payments.save(payment);
    events.publish("payment.captured", new PaymentCapturedEvent(
        payment.getId(),
        payment.getCourseId(),
        payment.getStudentId(),
        payment.getStudentEmail(),
        payment.getStudentName(),
        payment.getCourseTitle(),
        payment.getAmountInr()));
    return toResponse(payment);
  }

  private String createRazorpayOrder(long paise, String receipt) {
    String key = properties.getRazorpay().getKeyId() + ":" + properties.getRazorpay().getKeySecret();
    String basic = Base64.getEncoder().encodeToString(key.getBytes(StandardCharsets.UTF_8));
    try {
      JsonNode node = razorpay.post()
          .uri("/v1/orders")
          .header(HttpHeaders.AUTHORIZATION, "Basic " + basic)
          .contentType(MediaType.APPLICATION_JSON)
          .body(Map.of("amount", paise, "currency", "INR", "receipt", receipt))
          .retrieve()
          .body(JsonNode.class);
      if (node == null || node.path("id").asText().isBlank()) {
        throw new ApiException(HttpStatus.BAD_GATEWAY, "Razorpay did not return an order");
      }
      return node.path("id").asText();
    } catch (RestClientResponseException ex) {
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Razorpay could not create the order");
    }
  }

  private static PaymentResponse toResponse(Payment payment) {
    return new PaymentResponse(
        payment.getId(),
        payment.getCourseId(),
        payment.getCourseTitle(),
        payment.getStudentId(),
        payment.getAmountInr(),
        payment.getStatus().name(),
        payment.getRazorpayOrderId(),
        payment.getRazorpayPaymentId(),
        payment.getCreatedAt());
  }
}
