package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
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

  @Column(length = 20)
  private String publicCode;

  @Column(length = 80)
  private String department;

  private LocalDate originalFromDate;

  private LocalDate originalToDate;

  private LocalDate approvedFromDate;

  private LocalDate approvedToDate;

  @Column(length = 20)
  private String managerStatus;

  @Column(length = 500)
  private String managerRemarks;

  private UUID managerId;

  @Column(length = 160)
  private String managerName;

  private Instant managerActedAt;

  @Column(nullable = false, columnDefinition = "boolean not null default false")
  private boolean adminOverride;

  private UUID lastActorId;

  @Column(length = 160)
  private String lastActorName;

  @Column(length = 20)
  private String duration;

  @Column(length = 80)
  private String contactDetails;

  @Column(length = 500)
  private String handoverNotes;

  @Column(nullable = false)
  private Instant createdAt;

  private Instant updatedAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
    if (updatedAt == null) updatedAt = createdAt;
    if (status == null) status = "Pending";
    if (originalFromDate == null) originalFromDate = fromDate;
    if (originalToDate == null) originalToDate = toDate;
  }

  @PreUpdate
  void preUpdate() {
    updatedAt = Instant.now();
  }
}
