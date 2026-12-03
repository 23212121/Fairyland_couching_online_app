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
@Table(name = "school_homework")
public class SchoolHomework {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID classId;

  private UUID sectionId;

  private UUID subjectId;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, length = 200)
  private String title;

  @Column(length = 4000)
  private String instructions;

  private Instant dueAt;

  @Column(nullable = false, length = 16)
  private String status = "OPEN";

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
  }
}
