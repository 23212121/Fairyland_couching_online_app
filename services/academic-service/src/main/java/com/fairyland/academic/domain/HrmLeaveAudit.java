package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "hrm_leave_audit")
public class HrmLeaveAudit {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID requestId;

  @Column(nullable = false, length = 40)
  private String action;

  @Column(nullable = false)
  private UUID actorId;

  @Column(nullable = false, length = 160)
  private String actorName;

  @Column(nullable = false, length = 40)
  private String actorRole;

  @Column(nullable = false)
  private boolean adminOverride;

  @Column(length = 20)
  private String previousStatus;

  @Column(length = 20)
  private String newStatus;

  private LocalDate previousFromDate;

  private LocalDate previousToDate;

  private LocalDate newFromDate;

  private LocalDate newToDate;

  @Column(length = 800)
  private String reason;

  @Column(nullable = false)
  private boolean notifiedEmployee;

  @Column(nullable = false)
  private boolean notifiedManager;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
  }
}
