package com.fairyland.billing.domain;

public enum PaymentStatus {
  PENDING,
  CAPTURED,
  FAILED,
  PENDING_VERIFICATION,
  REJECTED,
  REFUNDED,
  CANCELLED
}
