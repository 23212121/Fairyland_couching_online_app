package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "school_grade_classes")
public class SchoolGradeClass {
  @Id
  private UUID id;

  @Column(nullable = false, length = 16)
  private String academicYear;

  @Column(nullable = false, length = 120)
  private String name;

  @Column(nullable = false, length = 32)
  private String code;

  @Column(length = 500)
  private String description;

  @Column(nullable = false)
  private int maxStudents = 150;

  @Column(nullable = false, length = 16)
  private String status = "ACTIVE";

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    Instant now = Instant.now();
    createdAt = now;
    updatedAt = now;
  }

  @PreUpdate
  void preUpdate() {
    updatedAt = Instant.now();
  }
}
