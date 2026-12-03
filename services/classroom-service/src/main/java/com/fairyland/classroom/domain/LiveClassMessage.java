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
@Table(name = "live_class_messages")
public class LiveClassMessage {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID liveClassId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false)
  private UUID teacherId;

  private UUID parentMessageId;

  @Column(nullable = false, length = 16)
  private String senderType;

  @Column(nullable = false, length = 2000)
  private String body;

  @Column(length = 120)
  private String studentName;

  @Column(nullable = false)
  private boolean answered;

  @Column(nullable = false, length = 24)
  private String messageStatus;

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
    if (messageStatus == null || messageStatus.isBlank()) {
      messageStatus = "SENT";
    }
  }
}
