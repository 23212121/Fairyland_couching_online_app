package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "hrm_attendance_corrections")
public class HrmAttendanceCorrection {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false, length = 160)
  private String personName;

  @Column(nullable = false)
  private LocalDate day;

  private LocalTime requestedIn;
  private LocalTime requestedOut;

  @Column(length = 500)
  private String reason;

  @Column(nullable = false, length = 20)
  private String status;

  @Column(length = 500)
  private String adminRemarks;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
    if (status == null) status = "Pending";
  }
}
