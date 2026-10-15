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
@Table(name = "support_messages")
public class SupportMessage {
  @Id
  private UUID id;

  @Column(name = "owner_id", nullable = false)
  private UUID ownerId;

  @Column(name = "owner_name", nullable = false)
  private String ownerName;

  @Column(name = "sender_id", nullable = false)
  private UUID senderId;

  @Column(name = "sender_name", nullable = false)
  private String senderName;

  @Column(name = "from_support", nullable = false)
  private boolean fromSupport;

  @Column(name = "peer_id")
  private UUID peerId;

  @Column(name = "peer_name")
  private String peerName;

  @Column(nullable = false, length = 2000)
  private String body;

  @Column(name = "sent_at", nullable = false)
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
