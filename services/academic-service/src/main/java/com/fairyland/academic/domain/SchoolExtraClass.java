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
@Table(name = "school_extra_classes")
public class SchoolExtraClass {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID classId;

  private UUID subjectId;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, length = 40)
  private String purpose = "REVISION";

  @Column(nullable = false)
  private LocalDate sessionDate;

  @Column(nullable = false, length = 5)
  private String startTime;

  @Column(nullable = false, length = 5)
  private String endTime;

  @Column(length = 64)
  private String room;

  @Column(nullable = false, length = 20)
  private String status = "SCHEDULED";

  @Column(nullable = false)
  private boolean selectAllStudents = true;

  @Column(nullable = false)
  private boolean notifyStudents = true;

  @Column(nullable = false)
  private boolean notifyParents = true;

  @Column(length = 1000)
  private String notes;

  private Instant notifiedAt;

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
