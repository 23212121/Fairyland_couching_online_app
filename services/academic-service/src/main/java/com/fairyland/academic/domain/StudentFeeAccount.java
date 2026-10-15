package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "student_fee_accounts")
public class StudentFeeAccount {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true)
  private UUID studentId;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal totalFee;

  @Column(nullable = false, length = 20)
  private String discountType;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal discountValue;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal netFee;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal amountReceived;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal outstanding;

  @Column(nullable = false, length = 20)
  private String paymentStatus;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
