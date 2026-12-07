package com.fairyland.billing.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "payment_verifications")
public class PaymentVerification {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID paymentId;

  @Column(length = 32)
  private String utrNumber;

  @Column(length = 240)
  private String receiptFileName;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 32)
  private PaymentStatus verificationStatus;

  private UUID verifiedBy;

  @Column(length = 1000)
  private String remarks;

  private Instant verifiedAt;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = Instant.now();
    }
  }
}
