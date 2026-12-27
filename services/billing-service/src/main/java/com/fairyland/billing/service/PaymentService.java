package com.fairyland.billing.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.billing.RazorpaySignatures;
import com.fairyland.billing.domain.Payment;
import com.fairyland.billing.domain.PaymentStatus;
import com.fairyland.billing.domain.PaymentVerification;
import com.fairyland.billing.repo.PaymentRepository;
import com.fairyland.billing.repo.PaymentVerificationRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.CourseQuote;
import com.fairyland.common.events.DomainEvents.PaymentCapturedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

@Service
public class PaymentService {
  private static final Logger log = LoggerFactory.getLogger(PaymentService.class);
  private static final Set<PaymentStatus> OPEN = Set.of(PaymentStatus.PENDING, PaymentStatus.PENDING_VERIFICATION);

  private final PaymentRepository payments;
  private final PaymentVerificationRepository verifications;
  private final AcademicClient academic;
  private final EventPublisher events;
  private final FairylandProperties properties;
  private final ObjectMapper objectMapper;
  private final RestClient razorpay = RestClient.builder().baseUrl("https://api.razorpay.com").build();

  @Autowired
  public PaymentService(
      PaymentRepository payments,
      PaymentVerificationRepository verifications,
      AcademicClient academic,
      EventPublisher events,
      FairylandProperties properties,
      ObjectMapper objectMapper) {
    this.payments = payments;
    this.verifications = verifications;
    this.academic = academic;
    this.events = events;
    this.properties = properties;
    this.objectMapper = objectMapper;
  }

  public record OrderResponse(
      UUID paymentId,
      String orderId,
      String keyId,
      long amountPaise,
      String currency,
      String courseTitle,
      String referenceCode,
      String method,
      String qrPayload,
      String qrImageUrl) {}

  public record UpiIntentResponse(
      UUID paymentId,
      String referenceCode,
      BigDecimal amountInr,
      String upiUri,
      String upiVpa,
      String merchantName,
      String courseTitle,
      String instructions,
      String qrPayload) {}

  public record PaymentResponse(
      UUID id,
      UUID courseId,
      String courseTitle,
      UUID studentId,
      String studentName,
      String studentEmail,
      BigDecimal amountInr,
      String status,
      String method,
      String referenceCode,
      String utrNumber,
      String razorpayOrderId,
      String razorpayPaymentId,
      String remarks,
      Instant createdAt,
      Instant capturedAt,
      Instant verifiedAt) {}

  @Transactional
  public OrderResponse createOrder(AuthenticatedUser student, UUID courseId) {
    return createOrder(student, courseId, null);
  }

  @Transactional
  public OrderResponse createOrder(AuthenticatedUser student, UUID courseId, UUID planId) {
    AccessGuard.requireCoachingAccess(student);
    requireStudent(student);
    if (!properties.razorpayConfigured()) {
      throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "Add Razorpay test keys before students can pay");
    }
    CourseQuote quote = requirePayableQuote(student, courseId, planId);
    Payment existing = openPayment(student.id(), courseId, "RAZORPAY");
    long paise = quote.amountInr().movePointRight(2).setScale(0, RoundingMode.HALF_UP).longValueExact();
    boolean sameQuote = existing != null
        && existing.getRazorpayOrderId() != null
        && existing.getAmountPaise() == paise
        && ((quote.planId() == null && existing.getPlanId() == null)
            || (quote.planId() != null && quote.planId().equals(existing.getPlanId())));
    if (sameQuote) {
      if (existing.getRazorpayQrId() == null && existing.getRazorpayQrUrl() == null) {
        attachQr(existing, quote);
        payments.save(existing);
      }
      return toOrder(existing, quote.title());
    }
    Payment payment = existing == null ? newPayment(student, quote, "RAZORPAY") : existing;
    payment.setAmountInr(quote.amountInr());
    payment.setAmountPaise(paise);
    payment.setPlanId(quote.planId());
    payment.setPlanName(quote.planName());
    payment.setValidityDays(quote.validityDays());
    payment.setStatus(PaymentStatus.PENDING);
    payments.save(payment);
    String orderId = createRazorpayOrder(paise, payment.getReferenceCode());
    payment.setRazorpayOrderId(orderId);
    payment.setRazorpayQrId(null);
    payment.setRazorpayQrUrl(null);
    attachQr(payment, quote);
    payments.save(payment);
    return toOrder(payment, quote.title());
  }

  @Transactional
  public UpiIntentResponse createUpiIntent(AuthenticatedUser student, UUID courseId, UUID planId) {
    AccessGuard.requireCoachingAccess(student);
    requireStudent(student);
    CourseQuote quote = requirePayableQuote(student, courseId, planId);
    Payment existing = openPayment(student.id(), courseId, "UPI_MANUAL");
    Payment payment = existing == null ? newPayment(student, quote, "UPI_MANUAL") : existing;
    payment.setAmountInr(quote.amountInr());
    payment.setAmountPaise(quote.amountInr().movePointRight(2).setScale(0, RoundingMode.HALF_UP).longValueExact());
    payment.setStatus(PaymentStatus.PENDING);
    payments.save(payment);
    return toUpi(payment);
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
      log.warn("Ignoring Razorpay webhook because RAZORPAY_WEBHOOK_SECRET is not set");
      return;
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

  @Transactional
  public PaymentResponse sync(AuthenticatedUser student, UUID paymentId) {
    Payment payment = requireOwned(student, paymentId);
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    if (!"RAZORPAY".equals(payment.getMethod())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only Razorpay orders can be synced");
    }
    String capturedId = payment.getRazorpayOrderId() == null ? null : fetchCapturedPaymentId(payment.getRazorpayOrderId());
    if (capturedId == null) {
      capturedId = fetchQrPaymentId(payment.getRazorpayQrId());
    }
    if (capturedId == null) {
      return toResponse(payment);
    }
    return capture(payment, capturedId);
  }

  @Transactional
  public PaymentResponse cancel(AuthenticatedUser student, UUID paymentId) {
    Payment payment = requireOwned(student, paymentId);
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      throw new ApiException(HttpStatus.CONFLICT, "A captured payment cannot be cancelled");
    }
    payment.setStatus(PaymentStatus.CANCELLED);
    payments.save(payment);
    return toResponse(payment);
  }

  @Transactional
  public PaymentResponse markFailed(AuthenticatedUser student, UUID paymentId, String reason) {
    Payment payment = requireOwned(student, paymentId);
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    payment.setStatus(PaymentStatus.FAILED);
    payment.setRemarks(reason);
    payments.save(payment);
    return toResponse(payment);
  }

  @Transactional
  public PaymentResponse submitManual(AuthenticatedUser student, UUID paymentId, String utr, String receiptFileName, String receiptNotes) {
    Payment payment = requireOwned(student, paymentId);
    if (!"UPI_MANUAL".equals(payment.getMethod())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Submit UTR only for UPI payments");
    }
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    String cleanUtr = utr == null ? "" : utr.trim().toUpperCase().replace(" ", "");
    if (cleanUtr.length() < 8) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the UTR / UPI transaction reference");
    }
    payment.setUtrNumber(cleanUtr);
    payment.setReceiptFileName(receiptFileName);
    payment.setReceiptNotes(receiptNotes);
    payment.setStatus(PaymentStatus.PENDING_VERIFICATION);
    payments.save(payment);
    PaymentVerification row = new PaymentVerification();
    row.setPaymentId(payment.getId());
    row.setUtrNumber(cleanUtr);
    row.setReceiptFileName(receiptFileName);
    row.setVerificationStatus(PaymentStatus.PENDING_VERIFICATION);
    verifications.save(row);
    return toResponse(payment);
  }

  @Transactional
  public PaymentResponse approve(AuthenticatedUser admin, UUID paymentId, String remarks) {
    AccessGuard.requireAdmin(admin);
    Payment payment = payments.findById(paymentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found"));
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    if (payment.getStatus() != PaymentStatus.PENDING_VERIFICATION && payment.getStatus() != PaymentStatus.PENDING) {
      throw new ApiException(HttpStatus.CONFLICT, "Only pending UPI payments can be approved");
    }
    payment.setRemarks(remarks);
    payment.setVerifiedBy(admin.id());
    payment.setVerifiedAt(Instant.now());
    saveVerification(payment, admin, PaymentStatus.CAPTURED, remarks);
    return capture(payment, payment.getUtrNumber() == null ? payment.getReferenceCode() : payment.getUtrNumber());
  }

  @Transactional
  public PaymentResponse reject(AuthenticatedUser admin, UUID paymentId, String remarks) {
    AccessGuard.requireAdmin(admin);
    Payment payment = payments.findById(paymentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found"));
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      throw new ApiException(HttpStatus.CONFLICT, "A captured payment cannot be rejected");
    }
    payment.setStatus(PaymentStatus.REJECTED);
    payment.setRemarks(remarks);
    payment.setVerifiedBy(admin.id());
    payment.setVerifiedAt(Instant.now());
    payments.save(payment);
    saveVerification(payment, admin, PaymentStatus.REJECTED, remarks);
    return toResponse(payment);
  }

  @Transactional
  public PaymentResponse refund(AuthenticatedUser admin, UUID paymentId, String remarks) {
    AccessGuard.requireAdmin(admin);
    Payment payment = payments.findById(paymentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found"));
    payment.setStatus(PaymentStatus.REFUNDED);
    payment.setRemarks(remarks);
    payment.setVerifiedBy(admin.id());
    payment.setVerifiedAt(Instant.now());
    payments.save(payment);
    saveVerification(payment, admin, PaymentStatus.REFUNDED, remarks);
    return toResponse(payment);
  }

  public List<PaymentResponse> mine(AuthenticatedUser user) {
    return payments.findByStudentIdOrderByCreatedAtDesc(user.id()).stream().map(PaymentService::toResponse).toList();
  }

  public List<PaymentResponse> all(AuthenticatedUser user) {
    AccessGuard.requireAdmin(user);
    return payments.findAllByOrderByCreatedAtDesc().stream().map(PaymentService::toResponse).toList();
  }

  public PaymentResponse get(AuthenticatedUser user, UUID paymentId) {
    Payment payment = payments.findById(paymentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found"));
    if (user.role().isAdmin()) {
      return toResponse(payment);
    }
    if (!payment.getStudentId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "That payment belongs to another student");
    }
    return toResponse(payment);
  }

  private PaymentResponse capture(Payment payment, String gatewayPaymentId) {
    if (payment.getStatus() == PaymentStatus.CAPTURED) {
      return toResponse(payment);
    }
    payment.setStatus(PaymentStatus.CAPTURED);
    if (payment.getRazorpayPaymentId() == null) {
      payment.setRazorpayPaymentId(gatewayPaymentId);
    }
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

  private CourseQuote requirePayableQuote(AuthenticatedUser student, UUID courseId, UUID planId) {
    CourseQuote quote = academic.quote(courseId, planId);
    if (!quote.published()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course is not open for enrollment");
    }
    if (quote.free() || quote.amountInr() == null || quote.amountInr().compareTo(BigDecimal.ZERO) <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course is free. Open it from your subject library.");
    }
    if (Instant.now().isAfter(quote.endAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "This course has ended");
    }
    AccessInfo access = academic.access(courseId, student.id(), student.role());
    if (access.state() == AccessState.ACTIVE || access.state() == AccessState.NOT_STARTED) {
      throw new ApiException(HttpStatus.CONFLICT, "You already bought this course");
    }
    if (access.state() != AccessState.NOT_ENROLLED && access.state() != AccessState.ENDED) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot buy this course");
    }
    return quote;
  }

  private Payment newPayment(AuthenticatedUser student, CourseQuote quote, String method) {
    Payment payment = new Payment();
    payment.setCourseId(quote.courseId());
    payment.setCourseTitle(quote.title());
    payment.setStudentId(student.id());
    payment.setStudentEmail(student.email());
    payment.setStudentName(student.fullName() == null ? student.email() : student.fullName());
    payment.setAmountInr(quote.amountInr());
    payment.setAmountPaise(quote.amountInr().movePointRight(2).setScale(0, RoundingMode.HALF_UP).longValueExact());
    payment.setMethod(method);
    payment.setPlanId(quote.planId());
    payment.setPlanName(quote.planName());
    payment.setValidityDays(quote.validityDays());
    payment.setReferenceCode(newReference());
    payment.setStatus(PaymentStatus.PENDING);
    return payment;
  }

  private Payment openPayment(UUID studentId, UUID courseId, String method) {
    return payments.findByStudentIdAndCourseIdAndStatusIn(studentId, courseId, OPEN).stream()
        .filter(item -> method.equals(item.getMethod()))
        .findFirst()
        .orElse(null);
  }

  private Payment requireOwned(AuthenticatedUser student, UUID paymentId) {
    requireStudent(student);
    Payment payment = payments.findById(paymentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found"));
    if (!payment.getStudentId().equals(student.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "That payment belongs to another student");
    }
    return payment;
  }

  private static void requireStudent(AuthenticatedUser student) {
    if (student.role() != com.fairyland.common.Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can buy a course");
    }
  }

  private void saveVerification(Payment payment, AuthenticatedUser admin, PaymentStatus status, String remarks) {
    PaymentVerification row = new PaymentVerification();
    row.setPaymentId(payment.getId());
    row.setUtrNumber(payment.getUtrNumber());
    row.setReceiptFileName(payment.getReceiptFileName());
    row.setVerificationStatus(status);
    row.setVerifiedBy(admin.id());
    row.setRemarks(remarks);
    row.setVerifiedAt(Instant.now());
    verifications.save(row);
  }

  private UpiIntentResponse toUpi(Payment payment) {
    String vpa = properties.getUpi().getVpa();
    String merchant = properties.getUpi().getMerchantName();
    String amount = payment.getAmountInr().setScale(2, RoundingMode.HALF_UP).toPlainString();
    String uri = "upi://pay?pa=" + encode(vpa)
        + "&pn=" + encode(merchant)
        + "&am=" + encode(amount)
        + "&cu=INR"
        + "&tn=" + encode("Course Enrollment " + payment.getCourseTitle())
        + "&tr=" + encode(payment.getReferenceCode());
    return new UpiIntentResponse(
        payment.getId(),
        payment.getReferenceCode(),
        payment.getAmountInr(),
        uri,
        vpa,
        merchant,
        payment.getCourseTitle(),
        properties.getUpi().getInstructions(),
        uri);
  }

  private String fetchCapturedPaymentId(String orderId) {
    String key = properties.getRazorpay().getKeyId() + ":" + properties.getRazorpay().getKeySecret();
    String basic = Base64.getEncoder().encodeToString(key.getBytes(StandardCharsets.UTF_8));
    try {
      JsonNode node = razorpay.get()
          .uri("/v1/orders/{id}/payments", orderId)
          .header(HttpHeaders.AUTHORIZATION, "Basic " + basic)
          .retrieve()
          .body(JsonNode.class);
      if (node == null) {
        return null;
      }
      for (JsonNode item : node.path("items")) {
        if ("captured".equals(item.path("status").asText()) || "authorized".equals(item.path("status").asText())) {
          return item.path("id").asText(null);
        }
      }
      return null;
    } catch (RestClientResponseException ex) {
      log.warn("Razorpay order lookup failed: {}", ex.getStatusCode());
      return null;
    }
  }

  private OrderResponse toOrder(Payment payment, String title) {
    return new OrderResponse(
        payment.getId(),
        payment.getRazorpayOrderId(),
        properties.getRazorpay().getKeyId(),
        payment.getAmountPaise(),
        "INR",
        title == null ? payment.getCourseTitle() : title,
        payment.getReferenceCode(),
        "RAZORPAY",
        qrPayload(payment),
        payment.getRazorpayQrUrl());
  }

  private void attachQr(Payment payment, CourseQuote quote) {
    JsonNode node = createRazorpayQr(payment, quote);
    if (node == null) {
      return;
    }
    String id = node.path("id").asText(null);
    if (id != null && !id.isBlank()) {
      payment.setRazorpayQrId(id);
    }
    String image = node.path("image_url").asText(null);
    if (image != null && !image.isBlank()) {
      payment.setRazorpayQrUrl(image);
    }
  }

  private String qrPayload(Payment payment) {
    String amount = payment.getAmountInr().setScale(2, RoundingMode.HALF_UP).toPlainString();
    String merchant = properties.getUpi().getMerchantName();
    return "upi://pay?pa=" + encode("success@razorpay")
        + "&pn=" + encode(merchant)
        + "&am=" + encode(amount)
        + "&cu=INR"
        + "&tn=" + encode(payment.getCourseTitle())
        + "&tr=" + encode(payment.getReferenceCode());
  }

  private JsonNode createRazorpayQr(Payment payment, CourseQuote quote) {
    String key = properties.getRazorpay().getKeyId() + ":" + properties.getRazorpay().getKeySecret();
    String basic = Base64.getEncoder().encodeToString(key.getBytes(StandardCharsets.UTF_8));
    try {
      return razorpay.post()
          .uri("/v1/payments/qr_codes")
          .header(HttpHeaders.AUTHORIZATION, "Basic " + basic)
          .contentType(MediaType.APPLICATION_JSON)
          .body(Map.of(
              "type", "upi_qr",
              "name", properties.getUpi().getMerchantName(),
              "usage", "single_use",
              "fixed_amount", true,
              "payment_amount", payment.getAmountPaise(),
              "description", quote.title(),
              "notes", Map.of(
                  "paymentId", payment.getId().toString(),
                  "courseId", quote.courseId() == null ? "" : quote.courseId().toString(),
                  "reference", payment.getReferenceCode())))
          .retrieve()
          .body(JsonNode.class);
    } catch (RestClientResponseException ex) {
      log.warn("Razorpay QR was not created: {}", ex.getStatusCode());
      return null;
    } catch (Exception ex) {
      log.warn("Razorpay QR was not created");
      return null;
    }
  }

  private String fetchQrPaymentId(String qrId) {
    if (qrId == null || qrId.isBlank()) {
      return null;
    }
    String key = properties.getRazorpay().getKeyId() + ":" + properties.getRazorpay().getKeySecret();
    String basic = Base64.getEncoder().encodeToString(key.getBytes(StandardCharsets.UTF_8));
    try {
      JsonNode node = razorpay.get()
          .uri("/v1/payments/qr_codes/{id}/payments", qrId)
          .header(HttpHeaders.AUTHORIZATION, "Basic " + basic)
          .retrieve()
          .body(JsonNode.class);
      if (node == null) {
        return null;
      }
      for (JsonNode item : node.path("items")) {
        String status = item.path("status").asText();
        if ("captured".equals(status) || "authorized".equals(status)) {
          return item.path("id").asText(null);
        }
      }
      return null;
    } catch (RestClientResponseException ex) {
      log.warn("Razorpay QR lookup failed: {}", ex.getStatusCode());
      return null;
    }
  }

  private String createRazorpayOrder(long paise, String receipt) {
    String key = properties.getRazorpay().getKeyId() + ":" + properties.getRazorpay().getKeySecret();
    String basic = Base64.getEncoder().encodeToString(key.getBytes(StandardCharsets.UTF_8));
    try {
      JsonNode node = razorpay.post()
          .uri("/v1/orders")
          .header(HttpHeaders.AUTHORIZATION, "Basic " + basic)
          .contentType(MediaType.APPLICATION_JSON)
          .body(Map.of("amount", paise, "currency", "INR", "receipt", receipt, "payment_capture", 1))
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

  private String newReference() {
    String raw = "FL" + Instant.now().toEpochMilli() + HexFormat.of().toHexDigits(ThreadLocalRandom.current().nextInt());
    return raw.substring(0, Math.min(24, raw.length())).toUpperCase();
  }

  private static String encode(String value) {
    return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8).replace("+", "%20");
  }

  private static PaymentResponse toResponse(Payment payment) {
    return new PaymentResponse(
        payment.getId(),
        payment.getCourseId(),
        payment.getCourseTitle(),
        payment.getStudentId(),
        payment.getStudentName(),
        payment.getStudentEmail(),
        payment.getAmountInr(),
        payment.getStatus().name(),
        payment.getMethod(),
        payment.getReferenceCode(),
        payment.getUtrNumber(),
        payment.getRazorpayOrderId(),
        payment.getRazorpayPaymentId(),
        payment.getRemarks(),
        payment.getCreatedAt(),
        payment.getCapturedAt(),
        payment.getVerifiedAt());
  }
}
