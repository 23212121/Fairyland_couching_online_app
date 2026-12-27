package com.fairyland.classroom.domain;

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
@Table(name = "live_classes")
public class LiveClass {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID subjectId;

  private UUID catalogSubjectId;

  private UUID batchId;

  private UUID chapterId;

  @Column(nullable = false)
  private String title;

  @Column(nullable = false)
  private Instant startAt;

  @Column(nullable = false)
  private Instant endAt;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(length = 255)
  private String topic;

  @Column(length = 2000)
  private String description;

  @Column(length = 120)
  private String className;

  @Column(length = 120)
  private String sectionName;

  @Column(length = 24)
  private String accessType;

  @Column(length = 24)
  private String status;

  @Column(length = 24)
  private String studentSelection;

  private Boolean recordingEnabled;

  private Boolean chatEnabled;

  private Instant startedAt;

  private Instant endedAt;

  @Column(nullable = false)
  private boolean reminderSent;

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
    if (accessType == null || accessType.isBlank()) {
      accessType = "PAID";
    }
    if (status == null || status.isBlank()) {
      status = "SCHEDULED";
    }
    if (studentSelection == null || studentSelection.isBlank()) {
      studentSelection = "ALL";
    }
    if (recordingEnabled == null) {
      recordingEnabled = Boolean.FALSE;
    }
    if (chatEnabled == null) {
      chatEnabled = Boolean.TRUE;
    }
  }
}
