package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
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
@Table(name = "video_upload_sessions")
public class VideoUploadSession {
  @Id
  private UUID id;

  @Column(nullable = false, length = 200)
  private String uploadId;

  @Column(nullable = false, length = 120)
  private String s3Bucket;

  @Column(nullable = false, length = 700)
  private String s3ObjectKey;

  @Column(nullable = false)
  private String fileName;

  @Column(nullable = false)
  private long fileSize;

  @Column(nullable = false)
  private String contentType;

  @Column(nullable = false)
  private long partSize;

  @Column(nullable = false)
  private int totalParts;

  @Column(nullable = false)
  private UUID teacherId;

  private UUID menuId;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 24)
  private UploadTarget uploadTarget = UploadTarget.MENU;

  private UUID contentLibraryId;

  private UUID catalogSubjectId;

  private UUID catalogCourseId;

  private UUID catalogChapterId;

  private UUID catalogLessonId;

  @Column(nullable = false)
  private boolean catalogPreview;

  @Column(nullable = false)
  private boolean catalogPublish = true;

  @Column(length = 255)
  private String title;

  @Column(length = 1000)
  private String description;

  private UUID menuFileId;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 24)
  private VideoUploadSessionStatus status;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  private Instant completedAt;

  @PrePersist
  void onCreate() {
    Instant now = Instant.now();
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = now;
    }
    updatedAt = now;
    if (status == null) {
      status = VideoUploadSessionStatus.INITIATED;
    }
  }

  @PreUpdate
  void onUpdate() {
    updatedAt = Instant.now();
  }
}