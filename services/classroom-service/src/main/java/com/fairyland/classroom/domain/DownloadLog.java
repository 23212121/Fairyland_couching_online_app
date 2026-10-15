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
@Table(name = "download_logs")
public class DownloadLog {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID recordingId;

  @Column(nullable = false)
  private UUID userId;

  @Column(nullable = false)
  private String title;

  @Column(nullable = false)
  private Instant downloadedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (downloadedAt == null) {
      downloadedAt = Instant.now();
    }
  }
}
