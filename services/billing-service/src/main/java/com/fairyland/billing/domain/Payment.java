package com.fairyland.billing.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "payments")
public class Payment {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private String courseTitle;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false)
  private String studentEmail;

  @Column(nullable = false)
  private String studentName;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal amountInr;

  @Column(nullable = false)
  private long amountPaise;

  @Column(unique = true)
  private String razorpayOrderId;

  private String razorpayPaymentId;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false)
  private PaymentStatus status;

  @Column(nullable = false)
  private Instant createdAt;

  private Instant capturedAt;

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
