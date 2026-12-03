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
@Table(name = "course_pricing_plans")
public class CoursePricingPlan {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false, length = 80)
  private String name;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal amountInr;

  @Column(nullable = false)
  private int validityDays;

  @Column(nullable = false)
  private boolean recommended;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
  }
}
