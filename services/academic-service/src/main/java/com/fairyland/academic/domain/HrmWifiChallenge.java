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
@Table(name = "hrm_wifi_challenge")
public class HrmWifiChallenge {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false, unique = true, length = 64)
  private String token;

  @Column(nullable = false)
  private Instant expiresAt;

  @Column(nullable = false)
  private boolean consumed;

  private String reportedSsid;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (expiresAt == null) expiresAt = Instant.now().plusSeconds(600);
  }
}
