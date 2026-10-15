package com.fairyland.billing.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.billing.service.PaymentService;
import com.fairyland.billing.service.PaymentService.OrderResponse;
import com.fairyland.billing.service.PaymentService.PaymentResponse;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/payments")
public class PaymentController {
  private final PaymentService payments;

  @Autowired
  public PaymentController(PaymentService payments) {
    this.payments = payments;
  }

  @PostMapping("/orders")
  public OrderResponse order(@Valid @RequestBody CreateOrderRequest body, HttpServletRequest request) {
    return payments.createOrder(CurrentUsers.require(request), body.courseId());
  }

  @PostMapping("/verify")
  public PaymentResponse verify(@Valid @RequestBody VerifyPaymentRequest body, HttpServletRequest request) {
    return payments.verify(CurrentUsers.require(request), body.orderId(), body.paymentId(), body.signature());
  }

  @PostMapping("/webhook/razorpay")
  public void webhook(HttpServletRequest request) throws Exception {
    String payload = new String(request.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
    payments.webhook(payload, request.getHeader("X-Razorpay-Signature"));
  }

  @GetMapping("/mine")
  public List<PaymentResponse> mine(HttpServletRequest request) {
    return payments.mine(CurrentUsers.require(request));
  }

  @GetMapping
  public List<PaymentResponse> all(HttpServletRequest request) {
    return payments.all(CurrentUsers.require(request));
  }

  public record CreateOrderRequest(@NotNull UUID courseId) {}

  public record VerifyPaymentRequest(@NotBlank String orderId, @NotBlank String paymentId, @NotBlank String signature) {}
}
