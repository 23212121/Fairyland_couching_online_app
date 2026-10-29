package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(
    name = "hrm_leave_days",
    uniqueConstraints = @UniqueConstraint(columnNames = {"request_id", "day"}))
public class HrmLeaveDay {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID requestId;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false)
  private LocalDate day;

  @Column(nullable = false, length = 20)
  private String dayStatus;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (dayStatus == null) dayStatus = "Requested";
  }
}
