package com.fairyland.communication.domain;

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
@Table(name = "chat_messages")
public class ChatMessage {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID senderId;

  @Column(nullable = false)
  private String senderName;

  @Column(nullable = false, length = 2000)
  private String body;

  @Column(nullable = false)
  private Instant sentAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (sentAt == null) {
      sentAt = Instant.now();
    }
  }
}
