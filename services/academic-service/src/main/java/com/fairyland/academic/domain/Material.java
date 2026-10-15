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
@Table(name = "materials")
public class Material {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID subjectId;

  private UUID folderId;

  @Column(nullable = false)
  private String title;

  @Column(length = 1000)
  private String description;

  @Column(length = 120)
  private String coverBucket;

  @Column(length = 700)
  private String coverObjectKey;

  @Column(name = "cover_s3_location", length = 1000)
  private String coverS3Location;

  private String coverContentType;

  private UUID coverStoredFileId;

  @Column(nullable = false)
  private String fileName;

  @Column(nullable = false, length = 700)
  private String objectKey;

  @Column(nullable = false, length = 120)
  private String bucket;

  @Column(name = "s3_location", nullable = false, length = 1000)
  private String s3Location;

  @Column(nullable = false)
  private UUID storedFileId;

  @Column(nullable = false)
  private String contentType;

  @Column(nullable = false)
  private long sizeBytes;

  @Column(nullable = false)
  private UUID uploadedBy;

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
