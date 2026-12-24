package com.fairyland.billing.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.billing.service.PaymentService;
import com.fairyland.billing.service.PaymentService.OrderResponse;
import com.fairyland.billing.service.PaymentService.PaymentResponse;
import com.fairyland.billing.service.PaymentService.UpiIntentResponse;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PaymentController {
  private final PaymentService payments;

  @Autowired
  public PaymentController(PaymentService payments) {
    this.payments = payments;
  }

  @PostMapping({"/api/payments/orders", "/api/coaching/payments/create-order", "/api/payment/create"})
  public OrderResponse order(@Valid @RequestBody CreateOrderRequest body, HttpServletRequest request) {
    return payments.createOrder(CurrentUsers.require(request), body.courseId(), body.planId());
  }

  @PostMapping({"/api/payments/verify", "/api/coaching/payments/verify", "/api/payment/verify"})
  public PaymentResponse verify(@Valid @RequestBody VerifyPaymentRequest body, HttpServletRequest request) {
    return payments.verify(CurrentUsers.require(request), body.orderId(), body.paymentId(), body.signature());
  }

  @PostMapping({"/api/payments/webhook/razorpay", "/api/coaching/payments/webhook"})
  public void webhook(HttpServletRequest request) throws Exception {
    String payload = new String(request.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
    payments.webhook(payload, request.getHeader("X-Razorpay-Signature"));
  }

  @PostMapping({"/api/payments/upi-intent", "/api/coaching/payments/upi-intent"})
  public UpiIntentResponse upi(@Valid @RequestBody CreateOrderRequest body, HttpServletRequest request) {
    return payments.createUpiIntent(CurrentUsers.require(request), body.courseId(), body.planId());
  }

  @PostMapping({"/api/payments/manual-submit", "/api/coaching/payments/manual-submit"})
  public PaymentResponse manual(@Valid @RequestBody ManualSubmitRequest body, HttpServletRequest request) {
    return payments.submitManual(
        CurrentUsers.require(request),
        body.paymentId(),
        body.utrNumber(),
        body.receiptFileName(),
        body.receiptNotes());
  }

  @PostMapping("/api/payments/{paymentId}/sync")
  public PaymentResponse sync(@PathVariable UUID paymentId, HttpServletRequest request) {
    return payments.sync(CurrentUsers.require(request), paymentId);
  }

  @PostMapping("/api/payments/{paymentId}/cancel")
  public PaymentResponse cancel(@PathVariable UUID paymentId, HttpServletRequest request) {
    return payments.cancel(CurrentUsers.require(request), paymentId);
  }

  @PostMapping("/api/payments/{paymentId}/failed")
  public PaymentResponse failed(
      @PathVariable UUID paymentId,
      @RequestBody(required = false) FailedRequest body,
      HttpServletRequest request) {
    return payments.markFailed(CurrentUsers.require(request), paymentId, body == null ? "Payment failed" : body.reason());
  }

  @GetMapping({"/api/payments/mine", "/api/coaching/payments/my-payments"})
  public List<PaymentResponse> mine(HttpServletRequest request) {
    return payments.mine(CurrentUsers.require(request));
  }

  @GetMapping("/api/payments/{paymentId}")
  public PaymentResponse one(@PathVariable UUID paymentId, HttpServletRequest request) {
    return payments.get(CurrentUsers.require(request), paymentId);
  }

  @GetMapping({"/api/payments", "/api/admin/coaching/payments"})
  public List<PaymentResponse> all(HttpServletRequest request) {
    return payments.all(CurrentUsers.require(request));
  }

  @PostMapping("/api/admin/coaching/payments/{paymentId}/approve")
  public PaymentResponse approve(
      @PathVariable UUID paymentId,
      @RequestBody(required = false) ReviewRequest body,
      HttpServletRequest request) {
    return payments.approve(CurrentUsers.require(request), paymentId, body == null ? null : body.remarks());
  }

  @PostMapping("/api/admin/coaching/payments/{paymentId}/reject")
  public PaymentResponse reject(
      @PathVariable UUID paymentId,
      @RequestBody(required = false) ReviewRequest body,
      HttpServletRequest request) {
    return payments.reject(CurrentUsers.require(request), paymentId, body == null ? "Rejected" : body.remarks());
  }

  @PostMapping("/api/admin/coaching/payments/{paymentId}/refund")
  public PaymentResponse refund(
      @PathVariable UUID paymentId,
      @RequestBody(required = false) ReviewRequest body,
      HttpServletRequest request) {
    return payments.refund(CurrentUsers.require(request), paymentId, body == null ? "Refunded" : body.remarks());
  }

  public record CreateOrderRequest(@NotNull UUID courseId, UUID planId) {}

  public record VerifyPaymentRequest(@NotBlank String orderId, @NotBlank String paymentId, @NotBlank String signature) {}

  public record ManualSubmitRequest(
      @NotNull UUID paymentId,
      @NotBlank String utrNumber,
      String receiptFileName,
      String receiptNotes) {}

  public record ReviewRequest(String remarks) {}

  public record FailedRequest(String reason) {}
}
