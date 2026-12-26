package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "school_grade_sections")
public class SchoolGradeSection {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID classId;

  @Column(nullable = false, length = 64)
  private String name;

  @Column(length = 120)
  private String displayName;

  @Column(length = 120)
  private String scheduleSummary;

  @Column(length = 80)
  private String scheduleDays;

  @Column(length = 500)
  private String description;

  @Column(length = 64)
  private String room;

  @Column(nullable = false)
  private int maxCapacity = 50;

  private UUID classTeacherId;

  @Column(nullable = false, length = 16)
  private String status = "ACTIVE";

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
