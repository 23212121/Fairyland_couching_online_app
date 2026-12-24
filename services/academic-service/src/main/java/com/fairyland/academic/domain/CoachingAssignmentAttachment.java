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
@Table(name = "coaching_assignment_attachments")
public class CoachingAssignmentAttachment {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID assignmentId;

  private UUID submissionId;

  @Column(nullable = false, length = 16)
  private String kind;

  @Column(nullable = false, length = 255)
  private String fileName;

  @Column(length = 128)
  private String contentType;

  @Column(nullable = false)
  private long sizeBytes;

  @Column(length = 128)
  private String bucket;

  @Column(nullable = false, length = 512)
  private String objectKey;

  @Column(length = 512)
  private String s3Location;

  private UUID uploadedBy;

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
  }
}