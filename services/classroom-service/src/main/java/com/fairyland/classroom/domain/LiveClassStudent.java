package com.fairyland.classroom.domain;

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
@Table(name = "live_class_students")
public class LiveClassStudent {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID liveClassId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false, length = 24)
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
    if (status == null || status.isBlank()) {
      status = "ASSIGNED";
    }
  }
}
