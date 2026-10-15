package com.fairyland.assessment.domain;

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
@Table(name = "attempts", uniqueConstraints = @UniqueConstraint(columnNames = {"quiz_id", "student_id"}))
public class Attempt {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID quizId;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false)
  private String studentName;

  @Column(nullable = false)
  private int score;

  @Column(nullable = false)
  private int total;

  @Column(nullable = false)
  private Instant startedAt;

  @Column(nullable = false)
  private Instant expiresAt;

  private Instant submittedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
