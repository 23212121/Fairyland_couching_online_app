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
@Table(name = "student_admissions")
public class StudentAdmission {
  @Id
  private UUID id;

  @Column(unique = true, length = 24)
  private String admissionCode;

  @Column(nullable = false, length = 160)
  private String fullName;

  @Column(nullable = false, length = 30)
  private String phone;

  @Column(nullable = false, length = 120)
  private String className;

  @Column(nullable = false)
  private LocalDate admissionDate;

  @Column(nullable = false, length = 160)
  private String parentName;

  @Column(nullable = false, length = 30)
  private String parentPhone;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
