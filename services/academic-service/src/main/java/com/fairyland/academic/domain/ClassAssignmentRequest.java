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
@Table(name = "class_assignment_requests")
public class ClassAssignmentRequest {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, length = 120)
  private String className;

  @Column(length = 32)
  private String sectionName;

  private UUID subjectId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  @Column(nullable = false, length = 5)
  private String startTime;

  @Column(nullable = false, length = 5)
  private String endTime;

  @Column(length = 64)
  private String days;

  @Column(length = 64)
  private String room;

  @Column(nullable = false, length = 16)
  private String status;

  @Column(nullable = false)
  private Instant requestedAt;

  private Instant reviewedAt;

  private UUID reviewerId;

  @Column(length = 500)
  private String note;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (requestedAt == null) requestedAt = Instant.now();
    if (status == null) status = "PENDING";
  }
}
