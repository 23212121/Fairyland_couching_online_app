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
@Table(name = "school_student_subjects")
public class StudentSubjectLink {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false)
  private UUID subjectId;

  private UUID sectionId;

  @Column(nullable = false, length = 16)
  private String status = "ACTIVE";

  @Column(nullable = false)
  private Instant assignedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (assignedAt == null) {
      assignedAt = Instant.now();
    }
    if (status == null || status.isBlank()) {
      status = "ACTIVE";
    }
  }
}