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
@Table(name = "class_periods")
public class ClassPeriod {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID teacherId;

  private UUID subjectId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  @Column(nullable = false, length = 120)
  private String className;

  @Column(length = 64)
  private String sectionName;

  @Column(nullable = false, length = 5)
  private String startTime;

  @Column(nullable = false, length = 5)
  private String endTime;

  @Column(length = 64)
  private String days;

  @Column(length = 64)
  private String room;

  @Column(length = 16)
  private String status;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
