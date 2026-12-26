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
@Table(name = "lesson_progress", uniqueConstraints = @UniqueConstraint(columnNames = {"lesson_id", "student_id"}))
public class LessonProgress {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID lessonId;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false)
  private int positionSeconds;

  @Column(nullable = false)
  private boolean completed;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (updatedAt == null) {
      updatedAt = Instant.now();
    }
  }
}
