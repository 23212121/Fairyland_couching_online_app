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
@Table(name = "hrm_leave_requests")
public class HrmLeaveRequest {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false, length = 160)
  private String personName;

  @Column(nullable = false, length = 40)
  private String leaveType;

  @Column(nullable = false)
  private LocalDate fromDate;

  @Column(nullable = false)
  private LocalDate toDate;

  @Column(length = 500)
  private String reason;

  @Column(nullable = false, length = 20)
  private String status;

  @Column(length = 500)
  private String approverRemarks;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
    if (status == null) status = "Pending";
  }
}
