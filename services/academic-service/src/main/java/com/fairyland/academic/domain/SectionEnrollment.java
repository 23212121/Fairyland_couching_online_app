package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "school_section_enrollments")
public class SectionEnrollment {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID sectionId;

  @Column(nullable = false)
  private UUID studentUserId;

  @Column(nullable = false, length = 16)
  private String status = "ACTIVE";

  @Column(nullable = false)
  private LocalDate enrolledAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (enrolledAt == null) {
      enrolledAt = LocalDate.now();
    }
  }
}
