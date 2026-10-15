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
@Table(name = "menu_file_logs")
public class MenuFileLog {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID menuFileId;

  @Column(nullable = false)
  private UUID menuId;

  @Column(nullable = false, length = 1000)
  private String menuPath;

  @Column(nullable = false)
  private String fileTitle;

  @Column(nullable = false)
  private UUID userId;

  @Column(nullable = false)
  private String userName;

  @Column(nullable = false, length = 40)
  private String action;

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
