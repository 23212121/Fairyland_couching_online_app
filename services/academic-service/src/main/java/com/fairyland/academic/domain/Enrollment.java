package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "enrollments", uniqueConstraints = {
    @UniqueConstraint(columnNames = {"course_id", "student_id"}),
    @UniqueConstraint(columnNames = {"payment_id"})
})
public class Enrollment {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID studentId;

  private UUID paymentId;

  private UUID planId;

  private Instant expiresAt;

  @Column(length = 32)
  private String status;

  private Instant activatedAt;

  private Integer lastExpiryNoticeDays;

  @Column(nullable = false)
  private Instant enrolledAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (enrolledAt == null) {
      enrolledAt = Instant.now();
    }
  }
}
