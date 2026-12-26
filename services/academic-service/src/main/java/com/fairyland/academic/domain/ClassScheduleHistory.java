package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "class_schedule_history")
public class ClassScheduleHistory {
  @Id
  private UUID id;

  private UUID periodId;

  private UUID teacherId;

  @Column(nullable = false, length = 24)
  private String action;

  @Column(length = 120)
  private String className;

  private UUID subjectId;

  @Column(length = 120)
  private String subjectName;

  @Column(length = 5)
  private String previousStart;

  @Column(length = 5)
  private String previousEnd;

  @Column(length = 64)
  private String previousDays;

  @Column(length = 5)
  private String newStart;

  @Column(length = 5)
  private String newEnd;

  @Column(length = 64)
  private String newDays;

  private UUID changedBy;

  @Column(nullable = false)
  private Instant changedAt;

  @Column(length = 500)
  private String note;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (changedAt == null) changedAt = Instant.now();
  }
}
