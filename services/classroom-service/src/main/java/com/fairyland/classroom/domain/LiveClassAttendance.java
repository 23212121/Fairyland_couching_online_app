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
@Table(name = "live_class_attendance")
public class LiveClassAttendance {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID liveClassId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false)
  private Instant joinedAt;

  private Instant leftAt;

  @Column(nullable = false)
  private long durationSeconds;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (joinedAt == null) {
      joinedAt = Instant.now();
    }
  }
}
