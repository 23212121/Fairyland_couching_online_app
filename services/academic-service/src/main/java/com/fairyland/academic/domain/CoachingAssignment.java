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
@Table(name = "coaching_assignments")
public class CoachingAssignment {
  @Id
  private UUID id;

  @Column(nullable = false, length = 200)
  private String title;

  @Column(length = 4000)
  private String instructions;

  private UUID classId;

  private UUID sectionId;

  private UUID subjectId;

  private UUID courseId;

  private UUID catalogSubjectId;

  private UUID chapterId;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false)
  private int maxMarks = 50;

  @Column(nullable = false)
  private int passMarks = 20;

  private Instant dueAt;

  @Column(nullable = false, length = 16)
  private String status = "PUBLISHED";

  @Column(nullable = false)
  private UUID createdBy;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void onCreate() {
    Instant now = Instant.now();
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = now;
    }
    updatedAt = now;
    if (status == null || status.isBlank()) {
      status = "PUBLISHED";
    }
  }

  @PreUpdate
  void onUpdate() {
    updatedAt = Instant.now();
  }
}
