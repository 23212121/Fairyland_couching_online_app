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
@Table(name = "learning_assignment_students")
public class LearningAssignmentStudent {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID assignmentId;

  @Column(nullable = false)
  private UUID studentUserId;

  @PrePersist
  void onCreate() {
    if (id == null) id = UUID.randomUUID();
  }
}