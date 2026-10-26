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
@Table(name = "school_section_subject_teachers")
public class SectionSubjectTeacher {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID sectionId;

  @Column(nullable = false)
  private UUID subjectId;

  @Column(nullable = false)
  private UUID teacherId;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
