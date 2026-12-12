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
@Table(name = "teacher_subjects")
public class TeacherSubject {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID teacherId;

  private UUID subjectId;

  @Column(nullable = false, length = 120)
  private String subjectName;

  @Column(nullable = false, length = 120)
  private String className;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
