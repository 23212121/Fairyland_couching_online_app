package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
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
@Table(name = "admission_sms")
public class AdmissionSms {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false, length = 20)
  private String fromNumber;

  @Column(nullable = false, length = 20)
  private String toNumber;

  @Column(nullable = false, length = 500)
  private String body;

  @Column(nullable = false, length = 20)
  private String status;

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
