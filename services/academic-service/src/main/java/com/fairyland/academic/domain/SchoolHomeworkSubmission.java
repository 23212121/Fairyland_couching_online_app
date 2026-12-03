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
@Table(name = "school_homework_submissions")
public class SchoolHomeworkSubmission {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID homeworkId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(length = 4000)
  private String answerText;

  @Column(nullable = false, length = 16)
  private String status = "PENDING";

  private Integer marks;

  @Column(length = 1000)
  private String remarks;

  private Instant submittedAt;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
  }
}
