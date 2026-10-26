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
@Table(name = "school_grade_subjects")
public class SchoolGradeSubject {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID classId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  @Column(nullable = false)
  private int weeklyPeriods = 5;

  @Column(nullable = false)
  private int maxMarks = 100;

  @Column(nullable = false)
  private int passMarks = 33;

  @Column(nullable = false)
  private boolean compulsory = true;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
