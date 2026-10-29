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
@Table(name = "school_extra_class_attendance")
public class SchoolExtraClassAttendance {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID extraClassId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false)
  private boolean present;

  private Instant markedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (markedAt == null) {
      markedAt = Instant.now();
    }
  }
}
