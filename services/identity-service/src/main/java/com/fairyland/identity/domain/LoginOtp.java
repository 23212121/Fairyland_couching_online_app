package com.fairyland.identity.domain;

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
@Table(name = "login_otps")
public class LoginOtp {
  @Id
  private UUID id;

  @Column(nullable = false, length = 255)
  private String destination;

  @Column(nullable = false, length = 16)
  private String channel;

  @Column(nullable = false, length = 64)
  private String otpHash;

  @Column(nullable = false)
  private Instant expiresAt;

  @Column(nullable = false)
  private boolean verified;

  @Column(nullable = false)
  private Instant createdAt;

  private Instant verifiedAt;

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
