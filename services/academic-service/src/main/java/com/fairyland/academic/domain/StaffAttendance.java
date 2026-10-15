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
@Table(name = "staff_attendance", uniqueConstraints = @UniqueConstraint(columnNames = {"person_id", "day"}))
public class StaffAttendance {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false)
  private LocalDate day;

  @Column(nullable = false)
  private boolean present;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
