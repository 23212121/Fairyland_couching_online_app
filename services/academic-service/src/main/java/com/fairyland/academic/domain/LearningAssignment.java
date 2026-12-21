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
@Table(name = "learning_assignments")
public class LearningAssignment {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID planId;

  @Column(nullable = false)
  private String title;

  private UUID sectionId;

  private UUID courseId;

  @Column(nullable = false, length = 24)
  private String status = "DRAFT";

  private Instant startAt;

  private Instant endAt;

  @Column(nullable = false)
  private UUID createdBy;

  private Instant publishedAt;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void onCreate() {
    Instant now = Instant.now();
    if (id == null) id = UUID.randomUUID();
    createdAt = now;
    updatedAt = now;
  }

  @PreUpdate
  void onUpdate() {
    updatedAt = Instant.now();
  }
}