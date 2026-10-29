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
@Table(name = "school_subject_master")
public class SchoolSubjectMaster {
  @Id
  private UUID id;

  @Column(nullable = false, length = 120, unique = true)
  private String name;

  @Column(nullable = false, length = 32, unique = true)
  private String code;

  @Column(length = 500)
  private String description;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
