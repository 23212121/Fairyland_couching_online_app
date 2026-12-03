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
@Table(name = "student_academic_history")
public class StudentAcademicHistory {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID recordId;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, length = 64)
  private String fieldName;

  @Column(length = 1000)
  private String previousValue;

  @Column(length = 1000)
  private String newValue;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
  }
}
