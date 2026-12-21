package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "student_content_progress")
public class StudentContentProgress {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID contentLibraryId;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false)
  private int positionSeconds;

  @Column(nullable = false)
  private int watchedSeconds;

  @Column(nullable = false)
  private int completionPercent;

  @Column(nullable = false)
  private boolean completed;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void onCreate() {
    if (id == null) id = UUID.randomUUID();
    updatedAt = Instant.now();
  }

  @PreUpdate
  void onUpdate() {
    updatedAt = Instant.now();
  }
}