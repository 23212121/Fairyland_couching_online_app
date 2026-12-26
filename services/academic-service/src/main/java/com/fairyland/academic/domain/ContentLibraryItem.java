package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "content_library")
public class ContentLibraryItem {
  @Id
  private UUID id;

  @Column(nullable = false)
  private String title;

  @Column(length = 4000)
  private String description;

  @Column(nullable = false, length = 24)
  private String contentType;

  private UUID catalogSubjectId;

  @Column(length = 200)
  private String topicLabel;

  @Column(nullable = false, length = 700)
  private String objectKey;

  @Column(nullable = false, length = 120)
  private String bucket;

  @Column(nullable = false, length = 1000)
  private String s3Location;

  @Column(nullable = false)
  private String fileName;

  @Column(nullable = false)
  private String contentMime;

  @Column(nullable = false)
  private long sizeBytes;

  private Integer durationSeconds;

  @Column(nullable = false, length = 24)
  private String status = "DRAFT";

  @Column(nullable = false)
  private UUID uploadedBy;

  private UUID approvedBy;

  private Instant approvedAt;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void onCreate() {
    Instant now = Instant.now();
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = now;
    updatedAt = now;
    if (status == null) status = "DRAFT";
  }

  @PreUpdate
  void onUpdate() {
    updatedAt = Instant.now();
  }
}