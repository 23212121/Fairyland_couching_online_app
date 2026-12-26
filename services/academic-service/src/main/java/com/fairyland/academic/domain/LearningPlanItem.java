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
@Table(name = "learning_plan_items")
public class LearningPlanItem {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID planId;

  @Column(nullable = false)
  private int sequenceNo;

  private UUID contentLibraryId;

  private UUID courseLessonId;

  @Column(nullable = false, length = 24)
  private String itemType;

  @Column(nullable = false)
  private String title;

  @Column(nullable = false)
  private boolean mandatory = true;

  private Instant availableFrom;

  private Instant availableUntil;

  @PrePersist
  void onCreate() {
    if (id == null) id = UUID.randomUUID();
  }
}