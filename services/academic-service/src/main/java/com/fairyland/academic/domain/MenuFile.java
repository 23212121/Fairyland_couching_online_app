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
@Table(name = "menu_files")
public class MenuFile {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID menuId;

  @Column(nullable = false, length = 1000)
  private String menuPath;

  @Column(nullable = false)
  private String title;

  @Column(length = 1000)
  private String description;

  @Column(length = 120)
  private String imageBucket;

  @Column(length = 700)
  private String imageObjectKey;

  @Column(name = "image_s3_location", length = 1000)
  private String imageS3Location;

  private String imageContentType;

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

  @Column(nullable = false, length = 40)
  private String kind;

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
