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
@Table(
    name = "coaching_assignment_submissions",
    uniqueConstraints = @UniqueConstraint(columnNames = {"assignment_id", "student_user_id"}))
public class CoachingAssignmentSubmission {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID assignmentId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(length = 8000)
  private String answerText;

  @Column(nullable = false, length = 16)
  private String status = "PENDING";

  private Integer marks;

  @Column(length = 2000)
  private String feedback;

  private Instant viewedAt;

  private Instant submittedAt;

  private Instant gradedAt;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void onCreate() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = Instant.now();
    }
    if (status == null || status.isBlank()) {
      status = "PENDING";
    }
  }
}
