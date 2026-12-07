package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(
    name = "school_student_notices",
    indexes = {
      @Index(name = "idx_school_notices_student", columnList = "student_user_id, created_at"),
      @Index(name = "idx_school_notices_unread", columnList = "student_user_id, read, archived")
    })
public class SchoolStudentNotice {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false, length = 32)
  private String category;

  @Column(nullable = false, length = 200)
  private String title;

  @Column(nullable = false, length = 2000)
  private String body;

  @Column(length = 160)
  private String link;

  @Column(length = 64)
  private String referenceId;

  @Column(nullable = false)
  private boolean read;

  @Column(nullable = false)
  private boolean archived;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = Instant.now();
    }
  }
}
