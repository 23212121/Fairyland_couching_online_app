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

  private UUID subjectMasterId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  @Column(length = 32)
  private String subjectCode;

  @Column(length = 32)
  private String publicId;

  @Column(nullable = false, length = 16)
  private String subjectType = "REGULAR";

  @Column(nullable = false)
  private int weeklyPeriods = 5;

  @Column(nullable = false)
  private int durationMinutes = 40;

  private UUID defaultTeacherId;

  @Column(length = 500)
  private String description;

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
