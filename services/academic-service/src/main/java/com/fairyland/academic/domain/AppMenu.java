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
@Table(name = "app_menus")
public class AppMenu {
  @Id
  private UUID id;

  private UUID parentId;

  @Column(nullable = false, length = 80)
  private String name;

  @Column(length = 1000)
  private String description;

  @Column(name = "class_name", length = 40)
  private String className;

  @Column(name = "route_path", length = 500)
  private String routePath;

  @Column(nullable = false)
  private boolean showDescription;

  @Column(length = 120)
  private String imageBucket;

  @Column(length = 700)
  private String imageObjectKey;

  @Column(name = "image_s3_location", length = 1000)
  private String imageS3Location;

  private String imageContentType;

  private UUID imageStoredFileId;

  @Column(nullable = false)
  private int sortOrder;

  @Column(nullable = false)
  private int depth;

  @Column(nullable = false, length = 1000)
  private String pathLabel;

  @Column(name = "s3_prefix", nullable = false, length = 1000)
  private String s3Prefix;

  @Column(nullable = false, length = 120)
  private String bucket;

  @Column(name = "s3_location", nullable = false, length = 1000)
  private String s3Location;

  @Column(nullable = false)
  private UUID createdBy;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    Instant now = Instant.now();
    if (createdAt == null) {
      createdAt = now;
    }
    if (updatedAt == null) {
      updatedAt = now;
    }
  }
}
