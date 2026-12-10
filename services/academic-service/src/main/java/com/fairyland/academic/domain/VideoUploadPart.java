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
@Table(name = "video_upload_parts")
public class VideoUploadPart {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID sessionId;

  @Column(nullable = false)
  private int partNumber;

  @Column(length = 80)
  private String etag;

  @Column(nullable = false)
  private long partSize;

  @Column(nullable = false, length = 24)
  private String status;

  private Instant uploadedAt;

  @PrePersist
  void onCreate() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (status == null) {
      status = "PENDING";
    }
  }
}