package com.fairyland.communication.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(
    name = "teacher_chat_messages",
    indexes = {
      @Index(name = "idx_teacher_chat_pair", columnList = "teacher_id, student_id, sent_at")
    })
public class TeacherChatMessage {
  @Id
  private UUID id;

  @Column(name = "teacher_id", nullable = false)
  private UUID teacherId;

  @Column(name = "student_id", nullable = false)
  private UUID studentId;

  @Column(name = "sender_id", nullable = false)
  private UUID senderId;

  @Column(name = "sender_name", nullable = false)
  private String senderName;

  @Column(nullable = false, length = 2000)
  private String body;

  @Column(name = "sent_at", nullable = false)
  private Instant sentAt;

  @Column(name = "read_at")
  private Instant readAt;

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
