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
@Table(name = "student_academic_records")
public class StudentAcademicRecord {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, length = 120)
  private String className;

  @Column(length = 32)
  private String sectionName;

  private UUID subjectId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  private Integer attendancePercent;

  private Integer testMarks;

  private Integer testMax = 100;

  @Column(length = 24)
  private String homeworkStatus;

  @Column(length = 32)
  private String performanceBand;

  @Column(length = 32)
  private String readingSkill;

  @Column(length = 32)
  private String writingSkill;

  @Column(length = 32)
  private String communicationSkill;

  @Column(length = 32)
  private String participation;

  @Column(length = 32)
  private String behaviour;

  @Column(length = 1000)
  private String remarks;

  @Column(length = 500)
  private String improvementAreas;

  @Column(length = 500)
  private String recommendedActivities;

  @Column(nullable = false)
  private Instant updatedAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    updatedAt = Instant.now();
  }

  @PreUpdate
  void preUpdate() {
    updatedAt = Instant.now();
  }
}
