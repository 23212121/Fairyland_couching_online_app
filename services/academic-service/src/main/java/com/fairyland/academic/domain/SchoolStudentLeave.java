package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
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
@Table(
    name = "school_student_leave",
    indexes = @Index(name = "idx_school_leave_student", columnList = "student_user_id, from_date"))
public class SchoolStudentLeave {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false, length = 32)
  private String leaveType;

  @Column(nullable = false)
  private LocalDate fromDate;

  @Column(nullable = false)
  private LocalDate toDate;

  @Column(length = 1000)
  private String reason;

  @Column(nullable = false, length = 16)
  private String status;

  @Column(nullable = false)
  private Instant createdAt;

  private Instant decidedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = Instant.now();
    }
    if (status == null) {
      status = "PENDING";
    }
  }
}
